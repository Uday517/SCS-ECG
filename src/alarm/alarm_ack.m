function st = alarm_ack(st)
%ALARM_ACK Acknowledge the active alarm: audio off, visual stays (FR-10).
if ~isempty(st) && st.active
    st.acknowledged = true;
end
end
