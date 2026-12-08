function st = session_init(cfg, varargin)
%SESSION_INIT Create a monitor session (engine, no UI).
%   ST = SESSION_INIT(CFG)
%   ST = SESSION_INIT(CFG, 'WallClock', true)   % the GUI's real clock
%   ST = SESSION_INIT(CFG, 'Generate', false)   % no synthetic signal yet;
%       the caller installs a recording with SESSION_RECORD (this is what the
%       patient monitor does, and it is what makes its start-up fast).
%
%   The session owns the simulated signal source, the playback cursor, the
%   beat/rhythm state, the alarm manager, the safety supervisor, the event
%   log and the scroll-back cursor. The UI only renders the frame that
%   SESSION_STEP returns and forwards button presses, which is what makes the
%   whole loop testable without a figure.
%
%   See also SESSION_STEP, SESSION_SCENARIO, SESSION_ACK, ECG_MONITOR.

if nargin < 1 || isempty(cfg), cfg = config(); end
wallClock = false;
generate  = true;
for k = 1:2:numel(varargin)
    switch lower(varargin{k})
        case 'wallclock', wallClock = varargin{k+1};
        case 'generate',  generate  = varargin{k+1};
    end
end

st = struct();
st.cfg        = cfg;
st.scenario   = "normal";
st.duration   = cfg.session_s;        % FR-15 + NFR-02: 30 min without a seam
st.tick       = cfg.tick_s;
st.window_s   = cfg.window_s;
st.display_s  = cfg.display_s;
st.n          = round(cfg.fs * st.tick);

st.t          = 0;                    % simulated time at the cursor [s]
st.loopStart  = 0;                    % time of the current playback pass
st.wallT      = 0;                    % wall clock since start [s]
st.wallClock  = wallClock;
st.clock      = tic;

if generate
    st.sig = generate_ecg(st.duration, 75, st.scenario, cfg);
else
    st.sig = struct('t', zeros(0,1), 'ecg', zeros(0,1), 'quality', strings(0,1));
end
st.pos        = 1;
st.tickCount  = 0;

st.role       = "physician";
st.patient    = struct('key', "normal", 'label', "synthetic", ...
                       'dataset', "", 'source', "sim", 'ecg_id', NaN, ...
                       'lead', "II");
st.rhythm     = struct('label', "unknown", 'asystole', false, 'vf', false, ...
                       'hr', NaN, 'cv', NaN, 'pvc', false, 'irregular', ...
                       false, 'suppressed', false, 'quality', "GOOD");
st.hr         = NaN;
st.quality    = "GOOD";
st.qmetrics   = struct();
st.beats      = struct('t_R', zeros(0,1), 'RR', zeros(0,1), ...
                       'HR', zeros(0,1), 'qrs_ms', zeros(0,1), ...
                       'quality', "GOOD", 'n', 0);
st.lastBeatT  = 0;                    % absolute time of the newest R peak
st.lastDataT  = 0;                    % wall time of the newest sample

st.alarm      = alarm_init();
st.log        = struct('timestamp', {}, 't', {}, 'type', {}, 'source', {}, ...
                       'value', {}, 'priority', {}, 'role', {}, 'id', {});
st.sup        = struct('tLastTick', NaN, 'maxGap', 0, 'stallCount', 0, ...
                       'selftestPassed', true, 'samplesSeen', 0);
st.selftest   = struct('passed', true, 'critical', true, ...
                       'failed', strings(1,0), 'checks', [], 'audio', true);
st.audio      = struct('playing', false, 'priority', 0, 'nextT', 0);
st.advisory   = struct('class', "unknown", 'confidence', 0, ...
                       'forecast', zeros(0,1), 'od', false);

st.freeze     = false;
st.freezePos  = 0;                    % sample number at the freeze moment
st.scrollBack = 0;                    % seconds before that moment

% Simulation fault injection (UC-08): true = the source delivers nothing.
st.inject     = struct('acquireFail', false);
end
