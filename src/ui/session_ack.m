function st = session_ack(st)
%SESSION_ACK Acknowledge the current alarm and record it (FR-10, FR-14).
%   The audio stops, the visual alarm stays, the event is in the log.
%
%   See also SESSION_SILENCE, ALARM_ACK.

[st.alarm, ev] = alarm_ack(st.alarm, st.t, st.role);
st.log = event_log_add(st.log, ev, st.role, session_context(st));
alarm_audio_stop(st.cfg);
st.audio.playing = false;
end
