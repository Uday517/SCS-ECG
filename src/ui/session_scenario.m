function st = session_scenario(st, name)
%SESSION_SCENARIO Switch the simulated rhythm and restart playback.
%   Clears the alarm state on purpose: a new scenario is a new situation.

st.scenario = string(name);
st.sig      = generate_ecg(st.duration, 75, st.scenario, st.cfg);
st.pos      = 1;
st.t        = 0;
st.alarm    = struct([]);
end
