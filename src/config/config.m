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
cfg.quality_flat_mv      = 0.05;  % flat-line threshold for LEAD_OFF

cfg = validate_config(cfg);
end
