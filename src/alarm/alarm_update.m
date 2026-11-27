function [st, events] = alarm_update(st, rhythm, cfg, tNow)
%ALARM_UPDATE One evaluation cycle of the alarm state machine.
%   [ST, EVENTS] = ALARM_UPDATE(ST, RHYTHM, CFG, TNOW)
%
%   ST is the persistent alarm state; pass struct([]) on the first call.
%   EVENTS is a cell array of event structs raised in this cycle:
%       id, cause, priority, t, kind (raised | cleared)
%
%   TODO (owner: alarm & supervisor):
%     - acknowledge/silence transitions and the 120 s re-raise timer (FR-10)
%     - the 3 s clearing delay (FR-09)
%     - technical alarms (LEAD_OFF, PANIC) and the safe state (SR-12)
%     - event log hook (FR-14)
%
%   See Design Specification section 9.2.

if nargin < 3 || isempty(cfg),  cfg = config(); end
if nargin < 4 || isempty(tNow), tNow = 0;      end

if isempty(st)
    st = struct('id', 0, 'active', false, 'cause', "", ...
                'priority', 0, 'acknowledged', false, 'silenced_until', -Inf);
end
events = {};

condition = "";
priority  = 0;
if rhythm.asystole
    condition = "asystole";        % highest priority (SR-02)
    priority  = 1;
elseif ~isnan(rhythm.hr) && rhythm.hr > cfg.hr_high
    condition = "tachycardia";
    priority  = 2;
elseif ~isnan(rhythm.hr) && rhythm.hr < cfg.hr_low
    condition = "bradycardia";
    priority  = 2;
end

if strlength(condition) > 0
    if ~st.active || st.cause ~= condition
        st.id             = st.id + 1;
        st.active         = true;
        st.cause          = condition;
        st.priority       = priority;
        st.acknowledged   = false;
        st.silenced_until = -Inf;
        events{end+1} = struct('id', st.id, 'cause', condition, ...
            'priority', priority, 't', tNow, 'kind', "raised"); %#ok<AGROW>
    end
elseif st.active
    events{end+1} = struct('id', st.id, 'cause', st.cause, ...
        'priority', st.priority, 't', tNow, 'kind', "cleared"); %#ok<AGROW>
    st.active         = false;
    st.cause          = "";
    st.priority       = 0;
    st.acknowledged   = false;
    st.silenced_until = -Inf;
end
end
