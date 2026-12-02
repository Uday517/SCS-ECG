function st = alarm_silence(st, cfg, tNow)
%ALARM_SILENCE Silence the audio for cfg.silence_time; the alarm re-raises
%   automatically if the condition persists (FR-10, SR-02).
if nargin < 2 || isempty(cfg),  cfg  = config(); end
if nargin < 3 || isempty(tNow), tNow = 0;        end
if ~isempty(st) && st.active
    st.silenced_until = tNow + cfg.silence_time;
    st.acknowledged   = true;
end
end
