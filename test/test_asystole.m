function n = test_asystole()
%TEST_ASYSTOLE A flat signal produces no beats and is alarmed after 4 s.
cfg = config();
[s, ~] = generate_ecg(10, 75, "asystole", cfg);
beats = detect_qrs(s, cfg);

assert(beats.n == 0, 'flat signal produced beats');
rhythm = rhythm_rules(beats, cfg, 10);
assert(rhythm.asystole, 'asystole not detected after 4 s');
assert(rhythm.label == "asystole", 'wrong rhythm label');
n = 3;
end
