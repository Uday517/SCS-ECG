function n = test_eventlog()
%TEST_EVENTLOG The event log is complete, newest first in the table, and
%   exportable as CSV (FR-14, FR-17, SR-09).
cfg = config();
file = [tempname '.csv'];
cleaner = onCleanup(@() delete_if_exists(file)); %#ok<NASGU>
n = 0;

log = event_log_add([], {}, "nurse");        % empty input stays empty
assert(isempty(log), 'an empty event list created a record');

asy = struct('label', "asystole", 'asystole', true, 'vf', false, ...
             'hr', NaN, 'quality', "GOOD");
st = alarm_init();
[st, ev1] = alarm_update(st, asy, cfg, 12.5);
[st, ev2] = alarm_ack(st, 13, "nurse");
[st, ev3] = alarm_silence(st, cfg, 14, "nurse");

log = event_log_add(log, ev1, "nurse");      % raised event: role fallback
log = event_log_add(log, ev2, "");
log = event_log_add(log, ev3, "");
assert(numel(log) == 3, 'events were not appended');
assert(log(1).type == "raised" && log(1).role == "nurse", ...
    'raised record lost its type or the role fallback');
assert(log(2).type == "acknowledged" && log(2).role == "nurse", ...
    'acknowledge record missing');
assert(log(3).type == "silenced", 'silence record missing');
assert(strlength(log(1).timestamp) > 0, 'record has no wall-clock timestamp');
n = n + 5;

rows = event_log_table(log);
assert(isequal(size(rows), [3 5]), 'table must have one row per record');
assert(contains(rows{1, 2}, 'SILENCED'), 'table is not newest first');
n = n + 2;

event_log_export(log, file);
txt   = fileread(file);
lines = strsplit(strtrim(txt), "\n");
assert(numel(lines) == 4, 'CSV must have a header and three records');
assert(contains(lines{1}, 'timestamp') && contains(lines{1}, 'role'), ...
    'CSV header is incomplete');
n = n + 2;

% SR-09: the log is append-only; exporting is a copy, not an edit.
assert(numel(log) == 3 && log(2).type == "acknowledged", ...
    'export modified the log');
n = n + 1;
end

function delete_if_exists(file)
if exist(file, 'file'), delete(file); end
end
