function [st, events] = alarm_fault(st, faults, cfg, tNow)
%ALARM_FAULT Technical alarms raised by the safety supervisor (SR-05, SR-12).
%   [ST, EVENTS] = ALARM_FAULT(ST, FAULTS, CFG, TNOW)
%
%   FAULTS is a string array of conditions that are true now:
%     "no_signal"  signal source or processing stopped delivering data (SR-01)
%     "stall"      the analysis tick did not complete in time (SR-05)
%     "selftest"   the start-up self-test failed (FR-18)
%
%   The supervisor owns its own scope, so a technical fault can never clear,
%   delay or mask a physiological alarm and vice versa (SR-06, SR-11).
%
%   See also SUPERVISOR_STEP, ALARM_UPDATE, ALARM_APPLY.

if nargin < 3 || isempty(cfg),  cfg  = config(); end
if nargin < 4 || isempty(tNow), tNow = 0;        end
if isempty(st), st = alarm_init(); end

faults = string(faults);
conds  = struct('cause', {}, 'text', {}, 'priority', {}, 'kind', {});

for f = faults(:)'
    switch f
        case "no_signal"
            conds(end+1) = condition("no_signal", "NO SIGNAL - DATA STALE", ...
                cfg.prio_no_signal); %#ok<AGROW>
        case "stall"
            conds(end+1) = condition("stall", "PROCESSING STALLED", ...
                cfg.prio_no_signal); %#ok<AGROW>
        case "selftest"
            conds(end+1) = condition("selftest", "SELF-TEST FAILED", ...
                cfg.prio_selftest); %#ok<AGROW>
        otherwise
            error('alarm:unknownFault', 'Unknown supervisor fault "%s".', f);
    end
end

[st, events] = alarm_apply(st, conds, "supervisor", cfg, tNow);
end

% ----------------------------------------------------------------------
function c = condition(cause, text, priority)
c = struct('cause', string(cause), 'text', string(text), ...
           'priority', priority, 'kind', "technical");
end
