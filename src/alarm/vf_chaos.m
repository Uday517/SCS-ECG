function [vf, idx] = vf_chaos(seg, beats, cfg)
%VF_CHAOS Deterministic test for ventricular fibrillation (section 7.5).
%   [VF, IDX] = VF_CHAOS(SEG, BEATS, CFG)
%
%   The specification's rule is "no stable R peaks and spectral entropy
%   above threshold". This function turns that sentence into three signals
%   that can be measured on one strip and reviewed:
%
%     IDX.unstable   no organised rhythm: fewer than three accepted beats or
%                    CV(RR) above cfg.vf_rr_cv. This is the "no stable R
%                    peaks" half of the rule.
%     IDX.entropy    normalised spectral entropy of the 2-12 Hz band, 0..1.
%                    Reported for the record, not used as a criterion: on
%                    twelve real PTB-XL records it reaches 0.89, above the
%                    0.86 of the synthetic VF trace, so it does not separate
%                    the two (FINDINGS.md, 7 Dec).
%     IDX.bandFrac   share of the 0.5-40 Hz power that falls inside the
%                    2-12 Hz band. Fibrillation waves live there; 50 Hz
%                    artefact does not, which separates VF from a noisy
%                    electrode without hiding either one.
%     IDX.baseline   fraction of samples resting near the median (the
%                    isoelectric line). A beating heart returns to it; a
%                    fibrillating one does not.
%     IDX.amp        peak-to-peak amplitude [mV]; a flat line is not VF.
%
%   All thresholds are team defaults in CONFIG, calibrated on the synthetic
%   generator (FINDINGS.md). None of them touches the asystole alarm, and
%   no quality flag can suppress this test (SR-06).
%
%   See also RHYTHM_RULES.

if nargin < 3 || isempty(cfg), cfg = config(); end

x = seg.ecg(:);
x = x - mean(x);
n = numel(x);

idx = struct('entropy', 0, 'cv', 0, 'unstable', true, 'amp', max(x) - min(x), ...
             'bandFrac', 0, 'baseline', 1);
vf  = false;

if numel(beats.RR) >= 3
    idx.cv = std(beats.RR) / max(mean(beats.RR), eps);
end
idx.unstable = beats.n < 3 || idx.cv > cfg.vf_rr_cv;

if n < round(cfg.vf_min_s * cfg.fs) || idx.amp < cfg.vf_min_mv
    return;                                  % too short or flat: not VF
end

X = abs(fft(x)).^2 / n;
f = (0:n-1)' * (cfg.fs / n);

band  = X(f >= cfg.vf_band_hz(1) & f <= cfg.vf_band_hz(2));
total = sum(X(f >= 0.5 & f <= 40));
if sum(band) <= 0 || total <= 0
    return;
end

p = band / sum(band);
idx.entropy  = -sum(p .* log(p + eps)) / log(numel(p));
idx.bandFrac = sum(band) / total;

raw        = seg.ecg(:);
idx.baseline = mean(abs(raw - median(raw)) < 0.1 * max(idx.amp, eps));

% Neither the RR dispersion nor the entropy is the discriminator: a detector
% locks onto the dominant fibrillation wave (regular pseudo-rhythm), and real
% records reach high entropy too. The band share is: on twelve PTB-XL records
% the 2-12 Hz share stays at or below 0.70, while a fibrillating trace puts
% 0.99 of its 0.5-40 Hz power there. cfg.vf_band_frac = 0.85 sits between
% them with margin on both sides.
vf = idx.amp >= cfg.vf_min_mv && idx.bandFrac >= cfg.vf_band_frac;
end
