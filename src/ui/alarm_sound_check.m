function alarm_sound_check()
%ALARM_SOUND_CHECK Play the three alarm patterns once each, in order
%   high, medium, low, so the room can be checked before a demo (FR-09).
%
%   Run it with the speakers at the level the demo will use; if nothing is
%   heard, the visual alarm still works and the self-test reports the missing
%   audio device.

cfg = config();
names = {'HIGH (asystole, VF)', 'MEDIUM (rate limits)', 'LOW (technical)'};
for p = 1:3
    y = alarm_tone(p, cfg);
    fprintf('%-22s %5.2f s, %d Hz, %d pulses\n', names{p}, ...
        numel(y)/cfg.audio_fs, cfg.audio_tone_hz(p), cfg.audio_pulses(p));
    sound(y, cfg.audio_fs);
    pause(numel(y)/cfg.audio_fs + 0.4);
    alarm_audio_stop(cfg);
end
fprintf('Alarm sound check finished.\n');
end
