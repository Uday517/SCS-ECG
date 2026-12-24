function st = session_arm(st)
%SESSION_ARM Start the wall clock and the watchdog baseline (SR-05).
%   Building the window, running the self-test and painting the first frame
%   cost several seconds on a cold MATLAB. That is start-up, not a stall, so
%   the watchdog must not count it: arm the supervisor after the first frame
%   and before the timer starts. From then on a gap larger than
%   cfg.watchdog_timeout is a real missed cycle.
%
%   See also SESSION_INIT, ECG_MONITOR.

st.clock         = tic;
st.wallT         = 0;
st.sup.tLastTick = NaN;
end
