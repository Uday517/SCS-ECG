function [s, truth] = generate_ecg(duration, hr, rhythm, cfg)
%GENERATE_ECG Synthetic ECG: Gaussian P-QRS-T waves plus noise.
%   [S, TRUTH] = GENERATE_ECG(DURATION, HR, RHYTHM, CFG)
%
%   S     struct with fields:
%           t        time vector [s]
%           ecg      signal [mV]
%           quality  string array, GOOD | POOR | LEAD_OFF
%   TRUTH struct with the true R-peak times, used as the test oracle.
%
%   RHYTHM: "normal" | "bradycardia" | "tachycardia" | "asystole" | "lead_off"
%
%   Model: x(t) = sum_k a_k * exp(-(t-mu_k)^2 / (2*b_k^2)) for P,Q,R,S,T.
%   See Design Specification section 7.2.

if nargin < 2 || isempty(hr),     hr = 75;        end
if nargin < 3 || isempty(rhythm), rhythm = "normal"; end
if nargin < 4 || isempty(cfg),    cfg = config(); end

fs  = cfg.fs;
t   = (0:1/fs:duration-1/fs)';
ecg = zeros(size(t));
r   = lower(string(rhythm));

if r == "asystole" || r == "lead_off"
    beatTimes = zeros(1,0);                % no electrical activity
elseif r == "bradycardia"
    beatTimes = 0.5 : 60/45 : duration;
elseif r == "tachycardia"
    beatTimes = 0.5 : 60/150 : duration;
else
    beatTimes = 0.5 : 60/hr : duration;
end

for tb = beatTimes
    ecg = ecg ...
        + gauss(t, tb - 0.20, 0.15, 0.025) ...   % P wave
        - gauss(t, tb - 0.02, 0.10, 0.008) ...   % Q wave
        + gauss(t, tb,        1.00, 0.010) ...   % R wave
        - gauss(t, tb + 0.02, 0.15, 0.008) ...   % S wave
        + gauss(t, tb + 0.25, 0.30, 0.040);      % T wave
end

% Noise model: baseline wander, 50 Hz mains, white noise (section 7.2).
noiseScale = 1;
if any(r == ["asystole" "lead_off"]), noiseScale = 0.05; end
ecg = ecg ...
    + noiseScale * 0.15 * sin(2*pi*0.25*t) ...
    + noiseScale * 0.05 * sin(2*pi*50*t) ...
    + noiseScale * 0.02 * randn(size(t));

quality = repmat("GOOD", numel(t), 1);
if r == "lead_off"
    ecg = zeros(size(t));                  % saturated / flat, see UC-07
    quality(:) = "LEAD_OFF";
end

s = struct('t', t, 'ecg', ecg, 'quality', quality);
truth = struct('t_R', beatTimes(:), 'hr', hr, 'rhythm', r);
end

function y = gauss(t, mu, a, b)
y = a * exp(-((t - mu).^2) / (2*b^2));
end
