function st = session_record(st, s, name)
%SESSION_RECORD Play a recorded ECG instead of the generator (UC-08 alt. 3a).
%   ST = SESSION_RECORD(ST, S, NAME) replaces the session signal with S, a
%   SignalSource struct such as LOAD_PTBXL returns, and restarts playback.
%   NAME labels the scenario, e.g. "ptbxl:1".
%
%   A PTB-XL record lasts 10 s, so it is repeated to the session length with
%   a continuous time axis; otherwise the analysis window would restart
%   every 10 s. The joins are visible as a small step in the trace.
%   Like SESSION_SCENARIO this clears the alarm state: a new recording is a
%   new situation.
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
st.alarm    = struct([]);
end
