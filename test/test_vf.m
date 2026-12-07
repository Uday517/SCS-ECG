function n = test_vf()
%TEST_VF VF is detected on a fibrillating trace only (issue #3, section 7.5).
cfg = config();
rng(0);
n = 0;

[s, ~] = generate_ecg(10, 75, "vf", cfg);
q = signal_quality(s.ecg, cfg);
s.quality = repmat(q, numel(s.t), 1);
beats  = detect_qrs(s, cfg);
rhythm = rhythm_rules(beats, cfg, s.t(end), NaN, s);
assert(rhythm.vf, 'VF not detected on the VF trace');
assert(rhythm.label == "vf", 'VF is not the rhythm label');
n = n + 2;

% The alarm is the highest priority and is raised by the alarm manager.
st = alarm_init();
[st, ~] = alarm_update(st, rhythm, cfg, s.t(end));
assert(st.active && st.priority == cfg.prio_vf && st.cause == "vf", ...
    'VF did not raise the highest priority alarm');
n = n + 1;

% No false VF on organised rhythms.
for name = ["normal", "bradycardia", "tachycardia", "irregular", "pvc"]
    [s, ~] = generate_ecg(10, 75, name, cfg);
    s.quality = repmat(signal_quality(s.ecg, cfg), numel(s.t), 1);
    b = detect_qrs(s, cfg);
    r = rhythm_rules(b, cfg, s.t(end), NaN, s);
    assert(~r.vf, sprintf('%s was classified as VF', name));
    n = n + 1;
end

% A short strip cannot be VF: not enough evidence.
[s, ~] = generate_ecg(1, 75, "vf", cfg);
b = detect_qrs(s, cfg);
r = rhythm_rules(b, cfg, s.t(end), NaN, s);
assert(~r.vf, 'VF was called on one second of signal');
n = n + 1;
end
