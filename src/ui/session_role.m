function st = session_role(st, role)
%SESSION_ROLE Remember who is operating the device (FR-13, SR-09).
%   The role is written into every event that this session logs, so the
%   record shows who acknowledged, silenced or reconfigured the monitor.
%
%   See also ACCESS_POLICY, EVENT_LOG_ADD.

st.role = lower(string(role));
end
