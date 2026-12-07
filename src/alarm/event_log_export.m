function file = event_log_export(log, file)
%EVENT_LOG_EXPORT Write the session log to a CSV file (FR-17, SR-09).
%   FILE = EVENT_LOG_EXPORT(LOG, FILE) writes one header line and one line
%   per record: timestamp, elapsed time, type, source, value, priority, role,
%   alarm id. Returns the path actually written.
%
%   The log is never edited through the interface (SR-09); the export is a
%   copy, so an exported report cannot change the record.

if nargin < 2 || isempty(file)
    error('eventlog:noFile', 'event_log_export needs a target file name');
end

fid = fopen(file, 'w');
if fid < 0
    error('eventlog:openFailed', 'cannot open "%s" for writing', file);
end
cleaner = onCleanup(@() fclose(fid));

fprintf(fid, 'timestamp,elapsed_s,type,source,value,priority,role,alarm_id\n');
for k = 1:numel(log)
    fprintf(fid, '%s,%.2f,%s,%s,"%s",%d,%s,%d\n', ...
        log(k).timestamp, log(k).t, log(k).type, log(k).source, ...
        log(k).value, log(k).priority, log(k).role, log(k).id);
end
end
