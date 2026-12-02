function y = preprocess_ecg(x, cfg)
%PREPROCESS_ECG Baseline removal and smoothing for the QRS detector.
%   Y = PREPROCESS_ECG(X, CFG)
%
%   v1 baseline: subtract a causal 0.4 s moving average (high-pass around
%   1 Hz) and smooth with a 3-point average. This chain was validated against
%   a Python prototype before being ported, which is why the detector's
%   absolute floor is calibrated in these units.
%
%   TODO (owner: signal processing): replace with the specified 0.5-40 Hz
%   Butterworth band-pass plus a 50 Hz notch (section 7.3) once the team can
%   measure on real PTB-XL records; keep the output contract and re-tune
%   cfg.qrs_floor afterwards.

if nargin < 2 || isempty(cfg), cfg = config(); end

x = x(:);
win = max(3, round(cfg.baseline_window_s * cfg.fs));
baseline = movmean(x, [win-1 0]);      % causal: uses current and past samples
y = x - baseline;
y = movmean(y, [2 0]);                 % 3-point smoothing
end
