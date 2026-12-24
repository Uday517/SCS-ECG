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
%   RHYTHM: "normal" | "bradycardia" | "tachycardia" | "irregular" |
%           "pvc" | "vf" | "asystole" | "noisy" | "lead_off"
%
%   The first six are the rhythms of FR-01/FR-06; "noisy" produces a POOR
%   quality trace and "lead_off" a flat or saturated one (UC-07).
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

% Per-beat amplitude and R width. Only PVC beats deviate from the model.
ampR  = [];
widthR = [];

if r == "asystole" || r == "lead_off"
    beatTimes = zeros(1,0);                % no electrical activity
elseif r == "vf"
    beatTimes = zeros(1,0);                % replaced by the chaos below
elseif r == "bradycardia"
    beatTimes = 0.5 : 60/45 : duration;
elseif r == "tachycardia"
    beatTimes = 0.5 : 60/150 : duration;
elseif r == "irregular"
    beatTimes = irregular_beats(0.5, 60/hr, duration);
elseif r == "pvc"
    [beatTimes, ampR, widthR] = pvc_beats(0.5, 60/hr, duration);
else
    beatTimes = 0.5 : 60/hr : duration;
end

if r == "vf"
    % Fibrillation: band-limited (2.5-10 Hz) noise with a wandering
    % amplitude envelope - no P-QRS-T complexes and no stable rate. A real
    % VF spectrum is broad and centred on 3-7 Hz; the many incommensurate
    % components reproduce that instead of a few sharp lines.
    ecg = zeros(size(t));
    for k = 1:40
        fk = 2.5 + 0.19 * k;                   % 2.7 ... 10.1 Hz
        ecg = ecg + sin(2*pi*fk*t + k*k);
    end
    ecg = ecg / max(abs(ecg));
    ecg = 1.3 * ecg .* (1 + 0.30*sin(2*pi*0.4*t)) ...
        + 0.12 * randn(size(t));
else
    for k = 1:numel(beatTimes)
        tb  = beatTimes(k);
        aR  = 1.00; bR = 0.010;
        if ~isempty(ampR),   aR = ampR(k);   end
        if ~isempty(widthR), bR = widthR(k); end
        ecg = ecg ...
            + gauss(t, tb - 0.20, 0.15,  0.025) ...   % P wave
            - gauss(t, tb - 0.02, 0.10,  0.008) ...   % Q wave
            + gauss(t, tb,        aR,    bR) ...      % R wave
            - gauss(t, tb + 0.02, 0.15,  0.008) ...   % S wave
            + gauss(t, tb + 0.25, 0.30,  0.040);      % T wave
    end
end

% Noise model: baseline wander, 50 Hz mains, white noise (section 7.2).
noiseScale = 1;
if any(r == ["asystole" "lead_off" "vf"]), noiseScale = 0.05; end
ecg = ecg ...
    + noiseScale * 0.15 * sin(2*pi*0.25*t) ...
    + noiseScale * 0.05 * sin(2*pi*50*t) ...
    + noiseScale * 0.02 * randn(size(t));

quality = repmat("GOOD", numel(t), 1);
if r == "noisy"
    % Bad electrode contact: mains pickup that the quality detector must
    % flag as POOR, without destroying the underlying rhythm (issue #2).
    ecg = ecg + 0.5 * sin(2*pi*50*t) + 0.10 * randn(size(t));
    quality(:) = "POOR";
elseif r == "lead_off"
    % UC-07 / section 7.2: an open electrode rails the amplifier, so the
    % trace is saturated, not flat. Both are LEAD_OFF; saturation is the
    % realistic one and it keeps the asystole timer (rightly) quiet.
    ecg = 5 * sign(sin(2*pi*0.7*t)) ...
        + 0.3 * sin(2*pi*50*t) ...
        + 0.2 * randn(size(t));
    quality(:) = "LEAD_OFF";
end

s = struct('t', t, 'ecg', ecg, 'quality', quality);
truth = struct('t_R', beatTimes(:), 'hr', hr, 'rhythm', r);
end

% ----------------------------------------------------------------------
function y = gauss(t, mu, a, b)
y = a * exp(-((t - mu).^2) / (2*b^2));
end

% ----------------------------------------------------------------------
function bt = irregular_beats(first, period, duration)
% Deterministic RR modulation, CV about 0.18 - above the 0.15 irregular
% threshold of section 7.5 and repeatable, so tests do not need a seed.
cycle = [1.00 0.72 1.22 0.88 1.18 0.95 1.30 0.80];
bt = first;
k  = 1;
while bt(end) < duration
    bt(end+1) = bt(end) + period * cycle(mod(k-1, numel(cycle)) + 1); %#ok<AGROW>
    k = k + 1;
end
bt = bt(bt < duration);
end

% ----------------------------------------------------------------------
function [bt, amp, wid] = pvc_beats(first, period, duration)
% Every fifth beat is premature and wide: RR about 0.6 of the sinus period,
% R wave wider (0.020 s) and taller, which is what the PVC rule looks for.
bt  = first;
amp = 1.00;
wid = 0.010;
k   = 1;
while bt(end) < duration
    if mod(k, 5) == 0
        step = 0.55 * period;
        a    = 1.35;
        w    = 0.040;         % ~140 ms at 15 % of the peak: a wide complex
    else
        step = period;
        a    = 1.00;
        w    = 0.010;
    end
    bt(end+1)  = bt(end) + step;  %#ok<AGROW>
    amp(end+1) = a;               %#ok<AGROW>
    wid(end+1) = w;               %#ok<AGROW>
    k = k + 1;
end
keep = bt < duration;
bt   = bt(keep);
amp  = amp(keep);
wid  = wid(keep);
end
