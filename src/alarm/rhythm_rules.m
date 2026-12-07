function rhythm = rhythm_rules(beats, cfg, tNow, lastBeatT, seg)
%RHYTHM_RULES Deterministic rhythm evaluation. This is the safety path.
%   RHYTHM = RHYTHM_RULES(BEATS, CFG, TNOW)
%   RHYTHM = RHYTHM_RULES(BEATS, CFG, TNOW, LASTBEATT, SEG)
%
%       rhythm.label     normal | bradycardia | tachycardia | irregular |
%                        pvc | asystole | vf | unknown
%       rhythm.asystole  logical (SR-02, H10)
%       rhythm.vf        logical, from VF_CHAOS
%       rhythm.hr        heart rate from the last cfg.hr_median_beats RR [bpm]
%       rhythm.cv        RR coefficient of variation
%       rhythm.pvc       true when a premature wide beat was seen
%       rhythm.quality   signal quality passed in with the beats
%       rhythm.suppressed true when the quality inhibited the label (FR-11)
%
%   LASTBEATT is the absolute time of the newest accepted R peak seen so far.
%   It carries the asystole timer across analysis windows: without it a beat
%   that slid out of the window would restart the timer. SEG is the analysed
%   segment and is only needed for the VF spectral test.
%
%   Everything here is simple, deterministic and reviewable; no classifier is
%   called, directly or indirectly (SR-11). The rate is computed from the
%   same RR intervals that the alarm manager uses (SR-07).

if nargin < 2 || isempty(cfg),      cfg      = config(); end
if nargin < 3 || isempty(tNow),     tNow     = 0;        end
if nargin < 4 || isempty(lastBeatT), lastBeatT = NaN;    end
if nargin < 5,                      seg      = [];       end

% ---- last accepted beat, across windows --------------------------------
if beats.n == 0
    lastBeat = lastBeatT;
else
    lastBeat = beats.t_R(end);
    if isfinite(lastBeatT)
        lastBeat = max(lastBeat, lastBeatT);
    end
end
if isempty(lastBeat) || ~isfinite(lastBeat)
    lastBeat = -Inf;
end
asystole = (tNow - lastBeat) > cfg.asystole_timeout;

% ---- rate and variability over the recent beats ------------------------
rrAll = beats.RR(:);
rr    = rrAll(max(1, end-9):end);                 % last 10 RR intervals
hr = NaN;
if numel(rr) >= 3
    hr = 60 / median(rr(max(1, end-cfg.hr_median_beats+1):end));
end
cv = NaN;
if numel(rr) >= 4
    cv = std(rr) / max(mean(rr), eps);
end

% ---- premature wide beat (section 7.5) ---------------------------------
% RR_i belongs to beat i+1, so the beat array is offset by one; both arrays
% must stay untrimmed here or the premature beat lands on the wrong complex.
pvc = false;
if numel(rrAll) >= 4 && numel(beats.qrs_ms) == beats.n && beats.n >= 2
    wide  = beats.qrs_ms(2:end) > cfg.pvc_qrs_ms;
    early = rrAll < cfg.pvc_rr_ratio * median(rrAll);
    n = min(numel(wide), numel(early));
    pvc = any(wide(1:n) & early(1:n));
end

% ---- VF (section 7.5, issue #3) ----------------------------------------
vf = false;
if ~isempty(seg)
    [vf, ~] = vf_chaos(seg, beats, cfg);
end

% ---- deterministic label ----------------------------------------------
suppressed = false;
if asystole
    label = "asystole";
elseif vf
    label = "vf";
elseif ~strcmpi(string(beats.quality), "GOOD")
    % FR-11: poor quality suppresses the rhythm conclusion, never the
    % asystole or VF alarm above (SR-06).
    label      = "unknown";
    suppressed = true;
elseif isnan(hr)
    label = "unknown";
elseif hr < cfg.hr_low
    label = "bradycardia";
elseif hr > cfg.hr_high
    label = "tachycardia";
elseif pvc
    label = "pvc";
elseif ~isnan(cv) && cv > cfg.irregular_cv
    label = "irregular";
else
    label = "normal";
end

rhythm = struct('label', label, 'asystole', asystole, 'vf', vf, ...
                'hr', hr, 'cv', cv, 'pvc', pvc, 'irregular', ...
                ~isnan(cv) && cv > cfg.irregular_cv, ...
                'suppressed', suppressed, 'quality', beats.quality);
end
