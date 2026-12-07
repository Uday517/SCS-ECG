function st = session_record(st, s, name)
%SESSION_RECORD Play a recorded ECG instead of the generator (UC-08 alt. 3a).
%   ST = SESSION_RECORD(ST, S, NAME) replaces the session signal with S, a
%   SignalSource struct such as LOAD_PTBXL returns, and restarts playback.
%   NAME labels the scenario, e.g. "ptbxl:1".
%
%   A PTB-XL record lasts 10 s, so it is repeated to the session length with
%   a continuous time axis; otherwise the analysis window would restart
%   every 10 s. The joins are visible as a small step in the trace.
%   Like SESSION_SCENARIO this clears the alarm state and resets the
%   analysis, the audio and the scroll cursor: a new recording is a new
%   situation (FR-14, UC-08 postcondition).
%
%   See also SESSION_SCENARIO, LOAD_PTBXL.

fs   = st.cfg.fs;
nRec = numel(s.ecg);
reps = max(1, ceil(st.duration * fs / nRec));

ecg     = repmat(s.ecg(:), reps, 1);
quality = repmat(s.quality(:), reps, 1);
t       = (0:numel(ecg)-1)' / fs;

st.scenario = string(name);
st.sig      = struct('t', t, 'ecg', ecg, 'quality', quality);
st.pos      = 1;
st.t        = 0;
st.loopStart = 0;
st.tickCount = 0;

st.beats     = struct('t_R', zeros(0,1), 'RR', zeros(0,1), 'HR', zeros(0,1), ...
                      'qrs_ms', zeros(0,1), 'quality', "GOOD", 'n', 0);
st.rhythm    = struct('label', "unknown", 'asystole', false, 'vf', false, ...
                      'hr', NaN, 'cv', NaN, 'pvc', false, 'irregular', ...
                      false, 'suppressed', false, 'quality', "GOOD");
st.hr        = NaN;
st.quality   = "GOOD";
st.lastBeatT = 0;
st.lastDataT = st.wallT;

st.alarm     = alarm_init();
st.audio     = struct('playing', false, 'priority', 0, 'nextT', 0);
alarm_audio_stop(st.cfg);

st.freeze     = false;
st.freezePos  = 0;
st.scrollBack = 0;

ev = struct('id', 0, 'cause', "record", 'text', "record " + string(name), ...
            'priority', 0, 'kind', "scenario", 't', st.t, 'role', st.role, ...
            'source', "SignalSource");
st.log = event_log_add(st.log, {ev}, st.role, session_context(st));
end
