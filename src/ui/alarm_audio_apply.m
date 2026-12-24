function alarm_audio_apply(cmd, y, fs, priority)
%ALARM_AUDIO_APPLY Play, repeat or stop the simulated alarm sound (FR-09).
%   ALARM_AUDIO_APPLY("play", Y, FS, PRIORITY)
%   ALARM_AUDIO_APPLY("stop", [], FS, 0)
%
%   One persistent AUDIOPLAYER per priority is reused. Calling SOUND again
%   and again (every pattern repeat, and again on acknowledge) creates and
%   destroys player objects faster than MATLAB's audio callback finishes,
%   which makes R2026b print "Invalid or deleted object" from its own
%   completion handler. Reusing three players removes that race and is also
%   cheaper: the waveform is built once per priority.
%
%   Nothing here decides *whether* to sound; that is ALARM_AUDIO_STEP.
%
%   See also ALARM_TONE, ALARM_AUDIO_STEP, ALARM_AUDIO_STOP.

persistent players
if isempty(players), players = cell(1, 3); end

cmd = lower(string(cmd));

% Stop first: the caller has decided that at most one pattern sounds now.
for k = 1:3
    p = players{k};
    if ~isempty(p) && isvalid(p)
        try
            stop(p);
        catch
            players{k} = [];
        end
    end
end

if cmd ~= "play" || isempty(y)
    return;
end
if priority < 1 || priority > 3
    return;
end

p = players{priority};
if isempty(p) || ~isvalid(p)
    p = audioplayer(y, fs);
    players{priority} = p;
end
play(p);
end
