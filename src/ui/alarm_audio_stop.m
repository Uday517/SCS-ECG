function alarm_audio_stop()
%ALARM_AUDIO_STOP Stop the simulated alarm sound immediately (FR-10).
%   MATLAB has no handle-based stop for SOUND, so the documented way is to
%   clear the sound object. Safe to call when nothing is playing.
%
%   See also ALARM_TONE, ALARM_AUDIO_STEP.

clear sound
end
