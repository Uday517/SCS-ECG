function R = mitbih_validate(split, cfg)
%MITBIH_VALIDATE Score the QRS detector against cardiologist annotations.
%   R = MITBIH_VALIDATE()        tune on DS1, report on DS2 (the full run)
%   R = MITBIH_VALIDATE('test')  report DS2 with the configuration as it is
%
%   For every record: read lead MLII at 360 Hz, resample to cfg.fs, run
%   DETECT_QRS, and match the detected R peaks to the reference beats with
%   the AAMI EC57 rule (within cfg.mitbih_match_s, each beat and each
%   detection used once). Prints one row per record and the pooled score.
%
%   Tuning: the detector's two calibration values (the absolute floor of the
%   integrated signal and the integration window) are chosen on DS1 only,
%   maximising the pooled F1. The reported numbers on DS2 are produced with
%   those parameters frozen, so they are an honest estimate, not a fit.
%
%   This is the evidence for FR-05 / NFR-07: the rate shown on the monitor
%   comes from the same detector, so "the BPM is right" is a claim about
%   these numbers, not about our own synthetic generator.
%
%   See also MITBIH_IDS, SCORE_BEATS, DETECT_QRS.

if nargin < 1 || isempty(split), split = 'tune-then-test'; end
if nargin < 2 || isempty(cfg),   cfg   = config();   end

split = lower(string(split));

if split == "tune-then-test"
    fprintf('\n%s\nMIT-BIH QRS DETECTION VALIDATION (AAMI EC57, %d ms match)\n%s\n', ...
        repmat('=',1,78), round(1000*cfg.mitbih_match_s), repmat('=',1,78));

    grid = struct('qrs_floor', {2e-3, 1e-3, 5e-4, 2e-4}, ...
                  'qrs_mwi_ms', {150, 150, 150, 150});
    best = struct('f1', -1);
    for g = 1:numel(grid)
        c = cfg;
        c.qrs_floor  = grid(g).qrs_floor;
        c.qrs_mwi_ms = grid(g).qrs_mwi_ms;
        fprintf('tuning on DS1: qrs_floor=%.0e, mwi=%d ms ... ', ...
            c.qrs_floor, c.qrs_mwi_ms);
        s1 = run_split('tune', c, false);
        fprintf('pooled Se %.3f  PPV %.3f  F1 %.3f\n', ...
            s1.pooled.se, s1.pooled.ppv, s1.pooled.f1);
        if s1.pooled.f1 > best.f1
            best = struct('f1', s1.pooled.f1, 'qrs_floor', c.qrs_floor, ...
                          'qrs_mwi_ms', c.qrs_mwi_ms, 'ds1', s1);
        end
    end

    fprintf('\nfrozen on DS1: qrs_floor=%.0e, mwi=%d ms (DS1 F1 %.3f)\n', ...
        best.qrs_floor, best.qrs_mwi_ms, best.f1);

    c = cfg;
    c.qrs_floor  = best.qrs_floor;
    c.qrs_mwi_ms = best.qrs_mwi_ms;

    fprintf('\n%s\nREPORTED ON DS2 (never used for tuning)\n%s\n', ...
        repmat('-',1,78), repmat('-',1,78));
    s2 = run_split('test', c, true);

    R = struct('chosen', rmfield(best, 'ds1'), 'tune', best.ds1, ...
               'test', s2, 'cfg', c, 'split', split);
    fprintf('\nDS2 pooled: Se %.3f, PPV %.3f, F1 %.3f over %d beats\n', ...
        s2.pooled.se, s2.pooled.ppv, s2.pooled.f1, s2.pooled.n);
    return;
end

R = run_split(split, cfg, true);
end

% ----------------------------------------------------------------------
function S = run_split(split, cfg, verbose)
ids = mitbih_ids(split);
tol = round(cfg.mitbih_match_s * cfg.fs);

nRec  = numel(ids);
recId = zeros(nRec,1); nRef = zeros(nRec,1);
tp = zeros(nRec,1); fp = zeros(nRec,1); fn = zeros(nRec,1);
se = nan(nRec,1); pp = nan(nRec,1);
done = false(nRec,1);

for k = 1:nRec
    id   = ids(k);
    base = fullfile(cfg.mitbih_root, sprintf('%03d', id));
    if ~isfile([base '.hea'])
        continue;
    end
    [sig, ref] = load_record(base, cfg);
    beats = detect_qrs(sig, cfg);
    m     = score_beats(round(beats.t_R * cfg.fs), ref, tol);

    recId(k) = id; nRef(k) = numel(ref);
    tp(k)=m.tp; fp(k)=m.fp; fn(k)=m.fn; se(k)=m.se; pp(k)=m.ppv; done(k)=true;

    if verbose
        fprintf('  %3d  beats %5d  tp %5d  fp %4d  fn %4d  Se %.3f  PPV %.3f\n', ...
            id, numel(ref), m.tp, m.fp, m.fn, m.se, m.ppv);
    end
end

keep = find(done);
rows = table(recId(keep), nRef(keep), tp(keep), fp(keep), fn(keep), ...
    se(keep), pp(keep), 'VariableNames', ...
    {'record','beats','tp','fp','fn','se','ppv'});

T = sum(tp); F = sum(fp); N = sum(fn);
p = struct('tp', T, 'fp', F, 'fn', N, ...
           'se', T/max(T+N,1), 'ppv', T/max(T+F,1));
p.f1 = 2*p.se*p.ppv/max(p.se+p.ppv, eps);
p.n  = T + N;

S = struct('split', string(split), 'rows', rows, 'pooled', p, ...
           'missing', string(ids(~done)));
end

% ----------------------------------------------------------------------
function [sig, ref] = load_record(base, cfg)
%LOAD_RECORD One MIT-BIH record as the detector expects it, plus the beats.
rec = read_mitbih(base);
x   = rec.mv(:, rec.lead);
y   = resample(x, cfg.fs, rec.fs);          % 360 -> 250 Hz, polyphase
t   = (0:numel(y)-1)' / cfg.fs;

ann      = read_atr([base '.atr']);
refBeats = mitbih_beats(ann);
ref      = round(refBeats * cfg.fs / rec.fs);

sig = struct('t', t, 'ecg', y, 'quality', repmat("GOOD", numel(t), 1));
end
