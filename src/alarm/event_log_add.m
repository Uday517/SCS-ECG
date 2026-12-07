function log = event_log_add(log, events, role, context)
%EVENT_LOG_ADD Append alarm and configuration events to the session log
%   (FR-14, SR-09). The log is append-only: nothing here modifies or removes
%   an existing record, which is what makes it evidence after the fact.
%
%   LOG = EVENT_LOG_ADD(LOG, EVENTS, ROLE)
%   LOG = EVENT_LOG_ADD(LOG, EVENTS, ROLE, CONTEXT)
%
%   EVENTS is a cell array of event structs from ALARM_UPDATE / ALARM_ACK /
%   ALARM_SILENCE with fields id, cause, text, priority, kind, t, role,
%   source. ROLE is the role of the person operating the device; it is used
%   when the event does not carry one (an automatically raised alarm).
%
%   CONTEXT is optional and carries what an auditor needs beside the event:
%   struct with fields patient (string), record (ecg_id, NaN allowed),
%   hr (bpm at the moment of the event) and rhythm (label). The screen shows
%   the short table; the CSV export carries all of it (FR-14, FR-17).
%
%   Record fields (Design Specification section 7.4): timestamp, type,
%   source, value, role, plus patient, record, hr, rhythm.
%
%   See also EVENT_LOG_TABLE, EVENT_LOG_EXPORT.

if nargin < 2 || isempty(events),  events  = {};  end
if nargin < 3 || isempty(role),    role    = "";  end
if nargin < 4 || isempty(context), context = struct(); end

ctx = struct('patient', "", 'record', NaN, 'hr', NaN, 'rhythm', "");
f = fieldnames(context);
for k = 1:numel(f)
    ctx.(f{k}) = context.(f{k});
end

if isempty(log)
    log = struct('timestamp', {}, 't', {}, 'type', {}, 'source', {}, ...
                 'value', {}, 'priority', {}, 'role', {}, 'id', {}, ...
                 'patient', {}, 'record', {}, 'hr', {}, 'rhythm', {});
end

for k = 1:numel(events)
    ev = events{k};
    if ~isfield(ev, 'role') || strlength(string(ev.role)) == 0
        ev.role = string(role);
    end
    log(end+1) = struct( ...
        'timestamp', string(datestr(now, 'yyyy-mm-dd HH:MM:SS')), ...
        't', ev.t, 'type', string(ev.kind), 'source', string(ev.source), ...
        'value', string(ev.text), 'priority', ev.priority, ...
        'role', string(ev.role), 'id', ev.id, ...
        'patient', string(ctx.patient), 'record', ctx.record, ...
        'hr', ctx.hr, 'rhythm', string(ctx.rhythm)); %#ok<AGROW>
end
end
