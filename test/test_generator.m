function n = test_generator()
%TEST_GENERATOR Signal shape and quality flags.
cfg = config();
[s, truth] = generate_ecg(10, 75, "normal", cfg);

assert(numel(s.t) == 10*cfg.fs, 'wrong number of samples');
assert(isequal(size(s.ecg), size(s.t)), 'signal/time length mismatch');
assert(numel(truth.t_R) >= 10, 'too few beats generated');
assert(all(s.quality == "GOOD"), 'quality must be GOOD');

[sf, ~] = generate_ecg(2, 75, "lead_off", cfg);
assert(all(sf.quality == "LEAD_OFF"), 'lead_off not flagged');
n = 5;
end
