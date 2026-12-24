function st = session_silence(st)
%SESSION_SILENCE Silence the audio for cfg.silence_time and record it
%   (FR-10, FR-14). The alarm returns by itself if the condition persists.
%
%   See also SESSION_ACK, ALARM_SILENCE.

[st.alarm, ev] = alarm_silence(st.alarm, st.cfg, st.t, st.role);
st.log = event_log_add(st.log, ev, st.role, session_context(st));
alarm_audio_stop(st.cfg);
st.audio.playing = false;
end
