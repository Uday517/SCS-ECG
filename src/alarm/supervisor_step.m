function [sup, faults] = supervisor_step(sup, tNow, lastDataT, cfg)
%SUPERVISOR_STEP Watchdog and stale-data supervision (SR-01, SR-05).
%   [SUP, FAULTS] = SUPERVISOR_STEP(SUP, TNOW, LASTDATAT, CFG)
%
%   TNOW and LASTDATAT are wall-clock seconds (TNOW-LASTDATAT is the age of
%   the newest sample). The caller passes a clock it controls, so the same
%   supervisor is testable headless and deterministic.
%
%   FAULTS is a string array to hand to ALARM_FAULT:
%     "stall"      the previous tick started more than cfg.watchdog_timeout
%                  ago, i.e. the loop was blocked (SR-05)
%     "no_signal"  no fresh data for more than cfg.stale_timeout (SR-01);
%                  stale data is never presented as live
%     "selftest"   the start-up self-test did not pass (FR-18)
%
%   A stall is detected when the loop runs again: MATLAB is single-threaded,
%   so the only honest watchdog possible on this platform is one that reports
%   a missed period the moment control returns. The measured gap is kept in
%   SUP.maxGap for the test report (Design Specification section 10.4).
%
%   See also ALARM_FAULT, SELF_TEST.

if nargin < 4 || isempty(cfg), cfg = config(); end
if isempty(sup)
    sup = struct('tLastTick', NaN, 'maxGap', 0, 'stallCount', 0, ...
                 'selftestPassed', true, 'samplesSeen', 0);
end

faults = strings(1, 0);

if isfinite(sup.tLastTick)
    gap = tNow - sup.tLastTick;
    sup.maxGap = max(sup.maxGap, gap);
    if gap > cfg.watchdog_timeout
        sup.stallCount = sup.stallCount + 1;
        faults(end+1)  = "stall";
    end
end
sup.tLastTick = tNow;

if ~isfinite(lastDataT) || (tNow - lastDataT) > cfg.stale_timeout
    faults(end+1) = "no_signal";
end

if ~sup.selftestPassed
    faults(end+1) = "selftest";
end
end
