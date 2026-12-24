function n = test_audio()
%TEST_AUDIO The audible alarm exists, differs by priority and repeats
%   (FR-09, FR-10). No sound is played during the test.
cfg = config();
n = 0;

y1 = alarm_tone(1, cfg);
y2 = alarm_tone(2, cfg);
y3 = alarm_tone(3, cfg);
assert(~isempty(y1) && all(isfinite(y1)), 'high alarm tone is empty');
assert(max(abs(y1)) <= 1 + eps && max(abs(y1)) > 0.1, ...
    'alarm tone is not scaled into (0, 1]');
assert(numel(y1) > numel(y2) && numel(y2) > numel(y3), ...
    'the pattern does not get shorter with lower priority');
n = n + 3;

% A pulse train, not a continuous tone: there must be silent gaps.
on  = cfg.audio_pulse_s(1);
gap = cfg.audio_gap_s(1);
assert(gap > 0, 'high-priority pattern has no gap between pulses');
firstGap = round(on*cfg.audio_fs) + (1:round(gap*cfg.audio_fs));
assert(all(abs(y1(firstGap)) < 1e-9), 'the gap between pulses is not silent');
n = n + 2;

% ---- scheduler ---------------------------------------------------------
as = [];
[as, a] = alarm_audio_step(as, false, 0, cfg, 0);
assert(a.cmd == "none" && ~as.playing, 'scheduler played while silent');

[as, a] = alarm_audio_step(as, true, 1, cfg, 1);
assert(a.cmd == "play" && numel(a.y) == numel(y1), ...
    'scheduler did not start the high pattern');
dur = numel(a.y) / cfg.audio_fs;

[as, a] = alarm_audio_step(as, true, 1, cfg, 1 + dur/2);
assert(a.cmd == "none", 'scheduler restarted the pattern too early');

[as, a] = alarm_audio_step(as, true, 1, cfg, 1 + dur + 0.01);
assert(a.cmd == "play", 'scheduler did not repeat the pattern (FR-09)');
n = n + 4;

% Acknowledgement or silence stops it (FR-10).
[as, a] = alarm_audio_step(as, false, 0, cfg, 1 + dur + 0.1);
assert(a.cmd == "stop" && ~as.playing, 'scheduler did not stop the sound');
[as, a] = alarm_audio_step(as, false, 0, cfg, 1 + dur + 0.2);
assert(a.cmd == "none", 'scheduler stopped an already stopped sound');
n = n + 2;

% A higher priority takes over immediately.
[as, ~] = alarm_audio_step(as, true, 3, cfg, 10);
[as, a] = alarm_audio_step(as, true, 1, cfg, 10.1);
assert(a.cmd == "play" && a.priority == 1, ...
    'escalation did not interrupt the low-priority sound (SR-02)');
n = n + 1;
end
