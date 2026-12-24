function st = alarm_init()
%ALARM_INIT Empty alarm-manager state (Design Specification section 9.2).
%   ST = ALARM_INIT() returns the idle state. It is equivalent to passing
%   struct([]) to ALARM_UPDATE, but it documents the field layout in one
%   place and lets tests start from a well-typed state.
%
%   Fields
%     id             last assigned alarm id (events carry it)
%     alarms         one record per active condition, see ALARM_APPLY
%     active         true when at least one alarm is listed
%     cause, text    highest-priority active alarm
%     priority       1 = high, 2 = medium, 3 = low (SR-02)
%     activeId       id of the highest-priority alarm
%     others         texts of the other active alarms (never hidden)
%     soundPriority  priority that the audio must play now, 0 = silent
%     audible        true while an alarm is not acknowledged/silenced
%     acknowledged   highest alarm no longer sounds, visual stays (FR-10)
%     silenced_until absolute time the silence expires
%     leadOffSince   start of the current LEAD_OFF episode (UC-07)
%
%   See also ALARM_UPDATE, ALARM_ACK, ALARM_SILENCE.

st = struct();
st.id             = 0;
st.alarms         = struct('id', {}, 'cause', {}, 'text', {}, 'kind', {}, ...
                           'priority', {}, 'state', {}, 'tRaised', {}, ...
                           'tFalse', {}, 'silencedUntil', {}, 'audible', {}, ...
                           'scope', {});
st.active         = false;
st.cause          = "";
st.text           = "";
st.priority       = 0;
st.activeId       = 0;
st.others         = strings(1, 0);
st.soundPriority  = 0;
st.audible        = false;
st.acknowledged   = false;
st.silenced_until = Inf;
st.leadOffSince   = NaN;
end
