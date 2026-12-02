function [label, metrics] = signal_quality(x, cfg)
%SIGNAL_QUALITY Classify a segment as GOOD / POOR / LEAD_OFF (SR-06).
%   [LABEL, METRICS] = SIGNAL_QUALITY(X, CFG)
%
%   LEAD_OFF  flat line or saturation - the electrode is not measuring
%   POOR      measurable but unreliable (TODO: mains ratio, EMG energy)
%   GOOD      usable for rhythm analysis
%
%   A LEAD_OFF segment must suppress rhythm analysis; a flat line is not
%   asystole (hazard H10).

if nargin < 2 || isempty(cfg), cfg = config(); end

x = x(:);
metrics = struct();
metrics.p2p       = max(x) - min(x);
metrics.flat      = metrics.p2p < cfg.quality_flat_mv;
metrics.saturated = mean(abs(x) > cfg.quality_sat_mv) > 0.05;

% Mains contamination: share of power in 48-52 Hz against the ECG band.
n  = numel(x);
X  = abs(fft(x - mean(x))).^2 / max(n,1);
f  = (0:n-1)' * (cfg.fs / n);
bandPower = @(lo,hi) sum(X(f >= lo & f <= hi));
metrics.mains_ratio = bandPower(48,52) / max(bandPower(5,40), eps);
metrics.flat_fraction = mean(abs(diff(x)) < 1e-6);

% TODO (owner: signal processing): add kurtosis (kSQI) and beat-agreement
% (bSQI) once a second detector exists. Thresholds are documented in the
% signal briefing; they are rules of thumb and must be calibrated on data.
metrics.poor = metrics.mains_ratio > cfg.quality_mains_ratio;

if metrics.flat || metrics.saturated
    label = "LEAD_OFF";
elseif metrics.poor
    label = "POOR";
else
    label = "GOOD";
end
end
