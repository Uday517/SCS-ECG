function s = display_seconds(cfg)
%DISPLAY_SECONDS Seconds of ECG on screen for the selected sweep speed (FR-04).
%   The reference is 25 mm/s, where cfg.display_s seconds fill the screen.
%   At 12.5 mm/s the same screen shows twice as long, at 50 mm/s half.
%
%   See also SESSION_STEP, ECG_MONITOR.

s = cfg.display_s * 25 / cfg.sweep_speed;
end
