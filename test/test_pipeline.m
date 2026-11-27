function n = test_pipeline()
%TEST_PIPELINE Tachycardia propagates from generator to alarm.
cfg = config();
[s, ~] = generate_ecg(6, 150, "tachycardia", cfg);
beats  = detect_qrs(s, cfg);
rhythm = rhythm_rules(beats, cfg, s.t(end));
[st, events] = alarm_update(struct([]), rhythm, cfg, s.t(end));

assert(rhythm.hr > cfg.hr_high, 'tachycardia not computed');
assert(st.active && st.cause == "tachycardia", 'alarm not raised');
assert(numel(events) == 1, 'expected exactly one event');
n = 3;
end
