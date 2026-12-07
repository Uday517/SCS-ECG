function st = alarm_refresh(st)
%ALARM_REFRESH Recompute the derived fields the UI and the audio read.
%   ST = ALARM_REFRESH(ST)
%
%   The alarm list is the truth. This function derives the single banner
%   alarm (highest priority, SR-02), the audio priority and the flags that
%   the screen shows, so no consumer has to invent its own ordering.
%
%   See also ALARM_APPLY.

if isempty(st) || isempty(st.alarms)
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
    return;
end

st.alarms = arrayfun(@set_audible, st.alarms);

% Highest priority first. Among equal priorities a condition that is still
% true beats one that is waiting out its clear delay, and the alarm raised
% first wins the remaining tie.
p        = [st.alarms.priority];
i        = [st.alarms.id];
clearing = double(~isnan([st.alarms.tFalse]));
[~, order] = sortrows([p(:), clearing(:), i(:)]);
top = st.alarms(order(1));

st.active         = true;
st.cause          = top.cause;
st.text           = top.text;
st.priority       = top.priority;
st.activeId       = top.id;
st.acknowledged   = top.state == "ACKNOWLEDGED";
st.silenced_until = top.silencedUntil;

rest = st.alarms(order(2:end));
st.others = string({rest.text});

% Audio follows the highest-priority alarm that is still audible. A silenced
% or acknowledged alarm does not keep a lower one quiet.
audible = st.alarms([st.alarms.audible]);
if isempty(audible)
    st.soundPriority = 0;
else
    st.soundPriority = min([audible.priority]);
end
st.audible = st.soundPriority > 0;
end

% ----------------------------------------------------------------------
function a = set_audible(a)
a.audible = a.state == "ACTIVE";
end
