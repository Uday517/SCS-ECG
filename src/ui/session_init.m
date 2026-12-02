function st = session_init(cfg)
%SESSION_INIT Create a monitor session state (engine, no UI).
%   The session owns a pre-generated recording, a playback cursor and the
%   alarm state. The UI only renders the frame it returns; keeping the two
%   apart is what makes the loop testable without a figure.
%
%   See also SESSION_STEP, SESSION_SCENARIO, LIVE_MONITOR.

if nargin < 1 || isempty(cfg), cfg = config(); end

st = struct();
st.cfg        = cfg;
st.scenario   = "normal";
st.duration   = 120;                 % s of pre-generated signal per scenario
st.tick       = 0.04;                % s per step  -> 25 Hz update
st.n          = round(cfg.fs * st.tick);
st.window_s   = 10;                  % analysis window
st.display_s  = 5;                   % visible window
st.t          = 0;
st.alarm      = struct([]);
st.rhythm     = struct('label', "unknown", 'asystole', false, 'vf', false, ...
                       'hr', NaN, 'quality', "GOOD");
st.hr         = NaN;
st.sig        = generate_ecg(st.duration, 75, st.scenario, cfg);
st.pos        = 1;
end
