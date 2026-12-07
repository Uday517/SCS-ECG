function [st, events] = alarm_ack(st, tNow, role)
%ALARM_ACK Acknowledge the sounding alarms: audio off, visual stays (FR-10).
%   [ST, EVENTS] = ALARM_ACK(ST, TNOW, ROLE)
%
%   The button acts on the audible group, as on a real monitor: one press
%   makes the unit quiet even when a physiological and a technical alarm are
%   active together. Every alarm keeps its own state (Design Specification
%   section 9.2) and stays listed until its condition has been false for
%   cfg.clear_delay.
%
%   Only the sound is suppressed: the cause, the priority and the flash
%   continue, so nothing is hidden from the nurse.
%
%   See also ALARM_SILENCE, ALARM_APPLY.

if nargin < 2 || isempty(tNow), tNow = 0;    end
if nargin < 3 || isempty(role), role = "";   end
if isempty(st), st = alarm_init(); end

events = {};
for k = 1:numel(st.alarms)
    a = st.alarms(k);
    if a.state == "ACKNOWLEDGED"
        continue;
    end
    a.state         = "ACKNOWLEDGED";
    a.silencedUntil = Inf;
    st.alarms(k)    = a;
    events{end+1} = event_of(a, tNow, role); %#ok<AGROW>
end

st = alarm_refresh(st);
end

% ----------------------------------------------------------------------
function ev = event_of(a, tNow, role)
ev = struct('id', a.id, 'cause', a.cause, 'text', a.text, ...
    'priority', a.priority, 'kind', "acknowledged", 't', tNow, ...
    'role', string(role), 'source', "AlarmManager");
end
