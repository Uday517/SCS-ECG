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
cfg.quality_mains_ratio  = 0.5;   % 48-52 Hz power / 5-40 Hz power

% Live loop and display (FR-03, FR-15, NFR-01, NFR-02)
cfg.display_s            = 5;     % s, visible window of the scrolling monitor
cfg.tick_s               = 0.04;  % s, one acquisition/analysis/alarm cycle (25 Hz)
cfg.window_s             = 10;    % s, analysis window handed to the detector
cfg.history_s            = 300;   % s, scroll-back buffer (FR-15: last 5 minutes)
cfg.session_s            = 1800;  % s of continuous signal per scenario (NFR-02)

% Alarm manager (FR-07..FR-11, SR-01, SR-02, section 9.2)
cfg.clear_delay          = 3;     % s, condition must be false this long to clear
cfg.stale_timeout        = 2;     % s, no new samples -> NO SIGNAL (SR-01)
cfg.lead_off_timeout     = 2;     % s, LEAD_OFF this long -> technical alarm (UC-07)
cfg.prio_asystole        = 1;     % 1 = high, 2 = medium, 3 = low
cfg.prio_vf              = 1;
cfg.prio_hr              = 2;
cfg.prio_no_signal       = 1;
cfg.prio_lead_off        = 2;
cfg.prio_selftest        = 1;

% Watchdog and start-up self-test (SR-05, FR-18)
cfg.watchdog_timeout     = 2;     % s, a tick later than this is a stall

% Deterministic rhythm rules on the last 10 beats (section 7.5)
cfg.irregular_cv         = 0.15;  % CV(RR) above this -> irregular rhythm
cfg.pvc_rr_ratio         = 0.8;   % RR_i < ratio * median(RR) -> premature
cfg.pvc_qrs_ms           = 120;   % ms, wide QRS supports a PVC
cfg.vf_rr_cv             = 0.35;  % RR dispersion above which a rate is not a rate
cfg.vf_entropy           = 0.70;  % normalised spectral entropy, 0..1
cfg.vf_band_frac         = 0.70;  % 2-12 Hz share of the 0.5-40 Hz power
cfg.vf_min_s             = 3;     % s of trace needed before calling VF
cfg.vf_band_hz           = [2 12];% Hz, band that carries fibrillation waves
cfg.vf_min_mv            = 0.15;  % p-p below this is a flat line, not VF

% Audible alarm (FR-09, section 9.3). Pattern per priority is simulated from
% the pulse conventions of IEC 60601-1-8; it is not a certified alarm sound.
cfg.audio_fs             = 8000;  % Hz, playback rate
cfg.audio_level          = 0.30;  % 0..1 amplitude of the tone
cfg.audio_tone_hz        = [960 660 480];  % carrier per priority 1..3
cfg.audio_pulse_s        = [0.15 0.15 0.12];  % s on-time per pulse
cfg.audio_gap_s          = [0.10 0.15 0.15];  % s off-time between pulses
cfg.audio_pulses         = [5 3 2];  % pulses per pattern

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
