function alarm_audio_stop(cfg)
%ALARM_AUDIO_STOP Stop the simulated alarm sound immediately (FR-10).
%   Safe to call when nothing is playing. The player objects are stopped,
%   not deleted, so MATLAB's audio callback never fires on a dead object.
%
%   See also ALARM_AUDIO_APPLY.

if nargin < 1 || isempty(cfg), cfg = config(); end
alarm_audio_apply("stop", [], cfg.audio_fs, 0);
end
