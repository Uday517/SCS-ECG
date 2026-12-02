function cfg = config()
%CONFIG Single source of truth for all thresholds and timings (NFR-05).
%   Values are team defaults taken from the Design Specification (section 7.4).
%   Every numeric constant used by the code must come from here.
%
%   See also VALIDATE_CONFIG.

cfg = struct();
cfg.fs                   = 250;   % Hz, sampling rate
cfg.hr_low               = 50;    % bpm  (SR-03 absolute bounds 30..100)
cfg.hr_high              = 120;   % bpm  (SR-03 absolute bounds 100..250)
cfg.asystole_timeout     = 4;     % s
cfg.silence_time         = 120;   % s
cfg.sweep_speed          = 25;    % mm/s (12.5 | 25 | 50)
cfg.gain                 = 10;    % mm/mV (5 | 10 | 20)
cfg.display_rate         = 10;    % Hz
cfg.history_length       = 300;   % s
cfg.confidence_threshold = 0.7;   % advisory only, never used for alarms
cfg.quality_flat_mv      = 0.05;  % flat-line threshold for LEAD_OFF [mV p-p]
cfg.quality_sat_mv       = 4.5;   % |x| above this counts as saturated [mV]
cfg.quality_mains_ratio  = 0.1;   % 48-52 Hz power / 5-40 Hz power

% QRS detection (Pan-Tompkins structure, validated on synthetic beats)
cfg.baseline_window_s    = 0.4;   % causal moving-average baseline remover
cfg.qrs_mwi_ms           = 150;   % moving-window integration length
cfg.qrs_refractory_ms    = 200;   % caps detection at 300 bpm
cfg.qrs_twave_ms         = 360;   % T-wave discrimination window
cfg.qrs_floor            = 0.002; % floor on integrated squared derivative [mV^2]
cfg.qrs_spki_init        = 0.25;  % initial signal-peak estimate, fraction of max
cfg.qrs_npki_init        = 0.05;  % initial noise-peak estimate
cfg.hr_median_beats      = 8;     % RR median window for the displayed HR

cfg = validate_config(cfg);
end
