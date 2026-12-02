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

% Recorded data: PTB-XL (FR-02, UC-08 alt. 3a; Wagner et al. 2020, CC BY 4.0).
% Downloaded on demand by FETCH_PTBXL into data/ptbxl/, never committed.
cfg.ptbxl_version        = "1.0.3";
cfg.ptbxl_url            = "https://physionet.org/files/ptb-xl/" + cfg.ptbxl_version + "/";
cfg.ptbxl_root           = fullfile(fileparts(fileparts(fileparts( ...
                               mfilename('fullpath')))), 'data', 'ptbxl');
cfg.ptbxl_records        = "hr";  % "hr" = records500 (500 Hz), "lr" = records100 (100 Hz)
cfg.ptbxl_lead           = "II";  % single lead, Design Specification section 8.7
cfg.ptbxl_demo_id        = 1;     % ecg_id played by the monitor's PTB-XL button
cfg.ptbxl_timeout        = 60;    % s, per download request
cfg.ptbxl_age_capped     = 300;   % PTB-XL stores ages of 90 and above as 300 (privacy)
cfg.ptbxl_fold_val       = 9;     % strat_fold for validation (1-8 are training)
cfg.ptbxl_fold_test      = 10;    % strat_fold held out for the final test (NFR-08)

% ECG paper grid on review screens (FR-04): 5 mm major and 1 mm minor
% squares, converted to seconds and mV through sweep_speed and gain.
cfg.paper_major_mm       = 5;     % mm
cfg.paper_minor_mm       = 1;     % mm

cfg = validate_config(cfg);
end
