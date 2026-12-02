function n = test_noise()
%TEST_NOISE Detection survives additive noise; a noisy flat line does not.
cfg = config();
rng(0);

[s, truth] = generate_ecg(10, 75, "normal", cfg);
s.ecg = s.ecg + 0.05*randn(size(s.ecg));
beats = detect_qrs(s, cfg);
hits = 0;
for k = 1:numel(truth.t_R)
    if any(abs(beats.t_R - truth.t_R(k)) < 0.08), hits = hits + 1; end
end
assert(hits >= 0.9*numel(truth.t_R), ...
    sprintf('detector lost beats under noise: %d/%d', hits, numel(truth.t_R)));
n = 1;

[sa, ~] = generate_ecg(10, 75, "asystole", cfg);
ba = detect_qrs(sa, cfg);
assert(ba.n == 0, 'noise on a flat line produced beats');
n = n + 1;
end
