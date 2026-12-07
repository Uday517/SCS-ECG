function [st, ok, msg] = session_setting(st, name, value)
%SESSION_SETTING Validate and apply a configuration change (FR-04, SR-03).
%   [ST, OK, MSG] = SESSION_SETTING(ST, NAME, VALUE)
%
%   The change is accepted only when the whole configuration still passes
%   VALIDATE_CONFIG: an out-of-range entry is rejected, never clamped, and
%   the old value is kept (SR-03). Every accepted change is written to the
%   event log with the role that made it (SR-09). The alarm limits live in
%   the session, not in the figure, so the alarm path always reads one copy.
%
%   NAME is one of hr_low, hr_high, asystole_timeout, silence_time,
%   sweep_speed, gain.
%
%   See also VALIDATE_CONFIG, EVENT_LOG_ADD.

allowed = ["hr_low" "hr_high" "asystole_timeout" "silence_time" ...
           "sweep_speed" "gain"];
name = string(name);
ok   = false;
msg  = "";

if ~any(name == allowed)
    msg = sprintf('"%s" is not a settable parameter', name);
    return;
end

candidate = st.cfg;
candidate.(char(name)) = value;

try
    candidate = validate_config(candidate); %#ok<NASGU>
catch ME
    msg = ME.message;
    return;
end

st.cfg = candidate;
ok  = true;
msg = sprintf('%s = %g', name, value);

ev = struct('id', 0, 'cause', name, 'text', "config " + msg, ...
            'priority', 0, 'kind', "config", 't', st.t, 'role', st.role, ...
            'source', "Operator");
st.log = event_log_add(st.log, {ev}, st.role, session_context(st));
end
