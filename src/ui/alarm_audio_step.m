function [as, action] = alarm_audio_step(as, audible, priority, cfg, tNow)
%ALARM_AUDIO_STEP Decide when the alarm sound starts, repeats or stops.
%   [AS, ACTION] = ALARM_AUDIO_STEP(AS, AUDIBLE, PRIORITY, CFG, TNOW)
%
%   The sound is decided here, away from the figure, so it can be tested
%   without an audio device. The caller executes ACTION:
%     "play"   alarm_audio_apply("play", ACTION.y, ACTION.fs, ACTION.priority)
%     "stop"   alarm_audio_stop(cfg)        - acknowledge or silence
%     "none"   nothing to do
%
%   The pattern of the highest audible priority repeats until the alarm is
%   acknowledged, silenced, cleared, or a higher priority takes over (FR-09,
%   FR-10, SR-02).
%
%   See also ALARM_TONE, ALARM_AUDIO_STOP.

if nargin < 4 || isempty(cfg),  cfg  = config(); end
if nargin < 5 || isempty(tNow), tNow = 0;        end
if isempty(as), as = struct('playing', false, 'priority', 0, 'nextT', 0); end

action = struct('cmd', "none", 'priority', 0, 'y', zeros(0, 1), ...
                'fs', cfg.audio_fs);

priority = round(priority);
if audible && priority >= 1 && priority <= 3
    if priority < as.priority || ~as.playing || tNow >= as.nextT
        y                = alarm_tone(priority, cfg);
        action.cmd       = "play";
        action.priority  = priority;
        action.y         = y;
        as.playing       = true;
        as.priority      = priority;
        as.nextT         = tNow + numel(y) / cfg.audio_fs;
    end
elseif as.playing
    action.cmd  = "stop";
    as.playing  = false;
    as.priority = 0;
end
end
