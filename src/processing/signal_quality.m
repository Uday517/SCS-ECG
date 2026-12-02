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
metrics.poor      = false;   % TODO: 50 Hz ratio, muscle-noise energy

if metrics.flat || metrics.saturated
    label = "LEAD_OFF";
elseif metrics.poor
    label = "POOR";
else
    label = "GOOD";
end
end
