function beats = detect_qrs(s, cfg)
%DETECT_QRS QRS detection: derivative-square-integration with adaptive thresholds.
%   BEATS = DETECT_QRS(S, CFG) consumes a sample struct (t, ecg, quality, mV)
%   and returns the frozen interface used downstream:
%       beats.t_R     R-peak times [s]
%       beats.RR      RR intervals [s]
%       beats.HR      instantaneous heart rate [bpm]
%       beats.quality signal quality of the analysed segment
%       beats.n       number of detected peaks
%
%   Structure follows Pan & Tompkins (1985): derivative, squaring, 150 ms
%   moving-window integration, adaptive thresholds (SPKI/NPKI), 200 ms
%   refractory and T-wave discrimination.
%
%   The parameter set was validated against a Python prototype on synthetic
%   beats: 12/12, 24/24 and 8/8 beats detected at 75, 150 and 45 bpm, zero
%   detections on asystole, and no loss with 0.05 mV additive noise.
%   Input must be in mV; a flat line returns no beats (hazard H10).

if nargin < 2 || isempty(cfg), cfg = config(); end

x = s.ecg(:);
if numel(x) < cfg.fs
    beats = empty_beats(s);
    return;
end

% LEAD_OFF / flat line: nothing to detect. Asystole is a *valid* flat trace,
% so the caller must combine this with signal_quality (H10).
if (max(x) - min(x)) < cfg.quality_flat_mv
    beats = empty_beats(s);
    return;
end

y = preprocess_ecg(x, cfg);                                  % baseline + smoothing
d = derivative5(y);                                          % emphasise QRS slope
w = max(1, round(cfg.qrs_mwi_ms/1000 * cfg.fs));
z = movmean(d.^2, [w-1 0]);                                  % integration, causal

idx = adaptive_peaks(z, cfg);
idx = reject_t_waves(idx, z, cfg);
idx = refine_fiducial(idx, y, cfg);

t_R = s.t(idx);
RR  = diff(t_R);
HR  = 60 ./ RR;
w   = qrs_width(y, idx, cfg);                                % QRS duration

beats = struct('t_R', t_R, 'RR', RR, 'HR', HR, ...
               'qrs_ms', w, 'quality', s.quality(1), 'n', numel(t_R));
end

% ----------------------------------------------------------------------
function w = qrs_width(y, idx, cfg)
% Width of each QRS at 15 % of its peak amplitude, in ms.
% Used by the PVC rule in RHYTHM_RULES; capped at 200 ms because a wider
% "complex" is baseline movement, not a depolarisation.
base = median(y);
w = zeros(numel(idx), 1);
limit = round(0.2 * cfg.fs);
for k = 1:numel(idx)
    p = idx(k);
    amp = y(p) - base;
    if amp <= 0
        w(k) = NaN;                   % not a positive R peak in this lead
        continue;
    end
    thr = base + 0.15 * amp;
    lo = p;
    while lo > 1 && (p - lo) < limit && y(lo) > thr
        lo = lo - 1;
    end
    hi = p;
    while hi < numel(y) && (hi - p) < limit && y(hi) > thr
        hi = hi + 1;
    end
    w(k) = (hi - lo) / cfg.fs * 1000;
end
end

% ----------------------------------------------------------------------
function y = derivative5(x)
% Five-point derivative of Pan-Tompkins, y[n] = (2x[n]+x[n-1]-x[n-3]-2x[n-4])/8.
y = zeros(size(x));
y(1:min(4,numel(x))) = x(1:min(4,numel(x)));
for n = 5:numel(x)
    y(n) = (2*x(n) + x(n-1) - x(n-3) - 2*x(n-4)) / 8;
end
end

% ----------------------------------------------------------------------
function idx = adaptive_peaks(z, cfg)
% SPKI/NPKI thresholding with an absolute floor.
% The floor keeps a noise-only segment (asystole with baseline wander) from
% producing detections once the running estimates are pulled down to zero.
maxz = max(z);
if ~(maxz > 0)
    idx = zeros(1,0);
    return;
end

spki = cfg.qrs_spki_init * maxz;
npki = cfg.qrs_npki_init * maxz;
refr = round(cfg.qrs_refractory_ms/1000 * cfg.fs);

idx  = zeros(1,0);
last = -Inf;
for n = 2:numel(z)-1
    if (n - last) < refr
        continue;                       % refractory period: 300 bpm ceiling
    end
    if ~(z(n) >= z(n-1) && z(n) > z(n+1))
        continue;                       % not a local maximum
    end
    thr = npki + 0.25 * (spki - npki);
    if z(n) > max(thr, cfg.qrs_floor)
        idx(end+1) = n; %#ok<AGROW>
        last = n;
        spki = 0.125*z(n) + 0.875*spki;
    else
        npki = 0.125*z(n) + 0.875*npki;
    end
end
end

% ----------------------------------------------------------------------
function idx = reject_t_waves(idx, z, cfg)
% A peak within 360 ms of the previous one and less than half its height is
% taken to be a T wave, not a QRS.
if numel(idx) < 2
    return;
end
tw = round(cfg.qrs_twave_ms/1000 * cfg.fs);
keep = idx(1);
for k = 2:numel(idx)
    p = idx(k);
    if (p - keep(end)) < tw && z(p) < 0.5 * z(keep(end))
        continue;
    end
    keep(end+1) = p; %#ok<AGROW>
end
idx = keep;
end

% ----------------------------------------------------------------------
function idx = refine_fiducial(idx, y, cfg)
% The integrated signal peaks *after* the QRS, typically 10 ms late, which
% puts the marker on the downslope. Pan-Tompkins locates the QRS on the
% integrated signal and then takes the fiducial point from the band-passed
% signal, which is what this does: search a short window around each
% detection for the R apex (lead II: the positive extremum).
pre  = round(0.12 * cfg.fs);
post = round(0.04 * cfg.fs);
for k = 1:numel(idx)
    lo = max(1, idx(k) - pre);
    hi = min(numel(y), idx(k) + post);
    [~, off] = max(y(lo:hi));
    idx(k) = lo + off - 1;
end
end

% ----------------------------------------------------------------------
function beats = empty_beats(s)
beats = struct('t_R', zeros(0,1), 'RR', zeros(0,1), 'HR', zeros(0,1), ...
               'qrs_ms', zeros(0,1), 'quality', s.quality(1), 'n', 0);
end
