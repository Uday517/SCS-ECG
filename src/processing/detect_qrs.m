function beats = detect_qrs(s, cfg)
%DETECT_QRS R-peak detection. Naive baseline; WP6 replaces it with Pan-Tompkins.
%   BEATS = DETECT_QRS(S, CFG) consumes a sample struct (t, ecg, quality)
%   and returns the fixed interface used by the rhythm and alarm modules:
%       beats.t_R     R-peak times [s]
%       beats.RR      RR intervals [s]
%       beats.HR      instantaneous heart rate [bpm]
%       beats.quality signal quality of the analysed segment
%       beats.n       number of detected peaks
%
%   TODO (owner: signal processing): band-pass 0.5-40 Hz, 50 Hz notch,
%   derivative/square/integration, adaptive threshold, refractory period.
%   See Design Specification section 7.3 and 7.4.

if nargin < 2 || isempty(cfg), cfg = config(); end

x = s.ecg(:) - mean(s.ecg);

% Flat line: no detectable electrical activity (LEAD_OFF, H10).
if max(abs(x)) < cfg.quality_flat_mv
    beats = empty_beats(s);
    return;
end

[pks, locs] = findpeaks(abs(x), ...
    'MinPeakHeight',   0.4 * max(abs(x)), ...
    'MinPeakDistance', round(0.2 * cfg.fs));   % 200 ms refractory

t_R = s.t(locs);
RR  = diff(t_R);
HR  = 60 ./ RR;

beats = struct('t_R', t_R, 'RR', RR, 'HR', HR, ...
               'quality', s.quality(1), 'n', numel(t_R));
end

function beats = empty_beats(s)
beats = struct('t_R', zeros(0,1), 'RR', zeros(0,1), 'HR', zeros(0,1), ...
               'quality', s.quality(1), 'n', 0);
end
