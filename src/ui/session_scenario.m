function st = session_scenario(st, name)
%SESSION_SCENARIO Switch the simulated rhythm and restart playback (UC-08).
%   ST = SESSION_SCENARIO(ST, NAME) with NAME one of normal, bradycardia,
%   tachycardia, irregular, pvc, vf, asystole, noisy, lead_off.
%
%   A new scenario is a new situation: the alarm state, the audio and the
%   scroll-back cursor are reset, the event log is kept and the switch is
%   written to it (FR-14, UC-08 postcondition).
%
%   See also SESSION_INIT, SESSION_STEP.

st.scenario = string(name);
st.sig      = generate_ecg(st.duration, 75, st.scenario, st.cfg);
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

ev = struct('id', 0, 'cause', "scenario", 'text', "scenario " + st.scenario, ...
            'priority', 0, 'kind', "scenario", 't', st.t, 'role', st.role, ...
            'source', "Simulator");
st.log = event_log_add(st.log, {ev}, st.role, session_context(st));
end
