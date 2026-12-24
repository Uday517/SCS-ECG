function p = pick_lead(rec, cfg)
%PICK_LEAD Choose the analysis lead of a recorded 12-lead ECG (FR-04, SR-07).
%   P = PICK_LEAD(REC, CFG) with REC from READ_WFDB returns
%       p.name    the chosen lead, e.g. "V5"
%       p.index   its column in REC.sig
%       p.ok      true when the chosen lead yields a plausible rhythm
%       p.table   one row per candidate: lead, beats, hr, cv, quality, ok
%
%   Why: the detector has an absolute floor, so a low-amplitude view (often
%   lead II in PTB-XL low-voltage records) loses beats and shows no rate,
%   while another view of the same heartbeat is fine (record 1: lead II 3 of
%   11 beats, V5 11 of 11).
%
%   The rule is deterministic and narrow: try II, V1 and V5; a candidate is
%   acceptable when it has at least three beats, a plausible rate, RR
%   dispersion below cfg.vf_rr_cv (no chaotic pseudo-rhythm) and a usable
%   signal; among the acceptable ones the one with the most beats wins, and a
%   tie goes to the earlier candidate, so lead II stays the default. If none is
%   acceptable, return the one with the most beats and set ok = false, so the
%   caller shows the under-sensed state instead of pretending.
%
%   One lead is chosen per record and that single lead feeds the display and
%   the alarms, so SR-07 (same beats) holds by construction.
%
%   See also LOAD_PTBXL, READ_WFDB, DETECT_QRS.

if nargin < 2 || isempty(cfg), cfg = config(); end

candidates = ["II" "V1" "V5"];
n = numel(candidates);

table_ = table('Size', [0 6], 'VariableTypes', ...
    {'string','double','double','double','string','logical'}, ...
    'VariableNames', {'lead','beats','hr','cv','quality','ok'});

names  = strings(n,1);
beats  = zeros(n,1);
hrs    = nan(n,1);
cvs    = nan(n,1);
quals  = strings(n,1);
oks    = false(n,1);
idx    = zeros(n,1);

for k = 1:n
    col = find(rec.names == candidates(k), 1);
    if isempty(col)
        names(k) = candidates(k);
        continue;
    end
    idx(k)   = col;
    names(k) = rec.names(col);

    x = rec.sig(:, col);
    if rec.fs ~= cfg.fs
        [pRat, qRat] = rat(cfg.fs / rec.fs);
        x = resample(x, pRat, qRat);
    end
    t = (0:numel(x)-1)' / cfg.fs;
    quality = repmat(signal_quality(x, cfg), numel(t), 1);

    s = struct('t', t, 'ecg', x, 'quality', quality);
    b = detect_qrs(s, cfg);

    beats(k) = b.n;
    quals(k) = quality(1);
    if b.n >= 3
        rr = b.RR;
        cvs(k) = std(rr) / max(mean(rr), eps);
        hrs(k) = 60 / median(rr);
    end

    oks(k) = b.n >= 3 && quals(k) ~= "LEAD_OFF" && ...
             isfinite(hrs(k)) && hrs(k) >= 25 && hrs(k) <= 250 && ...
             cvs(k) <= cfg.vf_rr_cv;
end

table_ = table(names, beats, hrs, cvs, quals, oks, 'VariableNames', ...
    {'lead','beats','hr','cv','quality','ok'});

if any(oks)
    % Most beats wins; a tie goes to the earlier candidate, so lead II stays
    % the default. Dispersion is only an acceptance gate: using it to break
    % ties decides on noise in the sixth decimal.
    cand = find(oks);
    [~, o] = sortrows([ -beats(cand), cand ]);
    best = cand(o(1));
    p = struct('name', names(best), 'index', idx(best), 'ok', true, ...
               'table', table_);
    return;
end

% Nothing usable: say so, and still show the view with the most beats.
[~, best] = max(beats);
if best == 0 || idx(best) == 0
    best = 1;                                   % lead II, the default view
    if idx(1) == 0, best = find(idx > 0, 1); end
end
p = struct('name', names(best), 'index', idx(best), 'ok', false, ...
           'table', table_);
end
