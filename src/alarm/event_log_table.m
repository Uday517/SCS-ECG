function rows = event_log_table(log)
%EVENT_LOG_TABLE The session log as a cell array for a uitable (FR-14).
%   ROWS = EVENT_LOG_TABLE(LOG) returns {time [mm:ss], type, value, prio,
%   role}, newest record first, ready for "Data" of a uitable.
%
%   See also EVENT_LOG_ADD, EVENT_LOG_EXPORT.

if isempty(log)
    rows = cell(0, 5);
    return;
end

n = numel(log);
rows = cell(n, 5);
for k = 1:n
    rows{n-k+1, 1} = sprintf('%02d:%04.1f', floor(log(k).t/60), mod(log(k).t, 60));
    rows{n-k+1, 2} = char(type_text(log(k).type));
    rows{n-k+1, 3} = char(log(k).value);
    rows{n-k+1, 4} = prio_text(log(k).priority);
    rows{n-k+1, 5} = char(role_text(log(k).role));
end
end

% ----------------------------------------------------------------------
function s = prio_text(p)
% One letter: the column is narrow, the banner carries the full word.
switch p
    case 1, s = 'H';
    case 2, s = 'M';
    case 3, s = 'L';
    otherwise, s = '-';
end
end

% ----------------------------------------------------------------------
function s = type_text(t)
switch lower(string(t))
    case "raised",       s = 'ALARM';
    case "reraised",     s = 'REARM';
    case "cleared",      s = 'CLEAR';
    case "acknowledged", s = 'ACK';
    case "silenced",     s = 'SILENCE';
    case "scenario",     s = 'RECORD';
    case "config",       s = 'CONFIG';
    otherwise,           s = upper(string(t));
end
end

% ----------------------------------------------------------------------
function s = role_text(r)
r = lower(string(r));
switch r
    case "physician", s = 'phys';
    case "nurse",     s = 'nurse';
    case "rescue",    s = 'rescue';
    case "patient",   s = 'pat';
    case "relative",  s = 'rel';
    otherwise,        s = r;
end
end
