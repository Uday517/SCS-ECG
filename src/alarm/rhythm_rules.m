function rhythm = rhythm_rules(beats, cfg, tNow)
%RHYTHM_RULES Deterministic rhythm evaluation. This is the safety path.
%   RHYTHM = RHYTHM_RULES(BEATS, CFG, TNOW)
%       rhythm.label    string: normal | bradycardia | tachycardia |
%                       asystole | unknown
%       rhythm.asystole logical
%       rhythm.vf       logical (TODO: spectral chaos test, section 7.5)
%       rhythm.hr       median heart rate [bpm] or NaN
%       rhythm.quality  signal quality
%
%   TODO (owner: signal processing / alarm): irregular rhythm, PVC,
%   ventricular fibrillation, quality gating (SR-06).

if nargin < 2 || isempty(cfg),   cfg = config(); end
if nargin < 3 || isempty(tNow),  tNow = 0;      end

if beats.n == 0
    lastBeat = -Inf;
else
    lastBeat = beats.t_R(end);
end
asystole = (tNow - lastBeat) > cfg.asystole_timeout;

if beats.n >= 3
    hr = median(beats.HR);
else
    hr = NaN;
end

if asystole
    label = "asystole";
elseif isnan(hr)
    label = "unknown";
elseif hr < cfg.hr_low
    label = "bradycardia";
elseif hr > cfg.hr_high
    label = "tachycardia";
else
    label = "normal";
end

rhythm = struct('label', label, 'asystole', asystole, 'vf', false, ...
                'hr', hr, 'quality', beats.quality);
end
