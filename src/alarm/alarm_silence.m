function [st, events] = alarm_silence(st, cfg, tNow, role)
%ALARM_SILENCE Stop the audio for cfg.silence_time; it re-raises itself
%   automatically if the condition persists (FR-10, SR-02).
%   [ST, EVENTS] = ALARM_SILENCE(ST, CFG, TNOW, ROLE)
%
%   The button acts on the audible group, so one press quiets the unit even
%   when several alarms are active. Each alarm keeps its own timer
%   (Design Specification section 9.2, SILENCED -> ACTIVE): a condition that
%   is still true when its timer expires sounds again.
%
%   Silencing is not acknowledgement: every visual element stays exactly as
%   it was.
%
%   See also ALARM_ACK, ALARM_APPLY.

if nargin < 2 || isempty(cfg),  cfg  = config(); end
if nargin < 3 || isempty(tNow), tNow = 0;        end
if nargin < 4 || isempty(role), role = "";       end
if isempty(st), st = alarm_init(); end

events = {};
for k = 1:numel(st.alarms)
    a = st.alarms(k);
    if a.state == "SILENCED"
        a.silencedUntil = tNow + cfg.silence_time;   % extend, do not stack
    else
        a.state         = "SILENCED";
        a.silencedUntil = tNow + cfg.silence_time;
    end
    st.alarms(k) = a;
    events{end+1} = struct('id', a.id, 'cause', a.cause, 'text', a.text, ...
        'priority', a.priority, 'kind', "silenced", 't', tNow, ...
        'role', string(role), 'source', "AlarmManager"); %#ok<AGROW>
end

st = alarm_refresh(st);
end
