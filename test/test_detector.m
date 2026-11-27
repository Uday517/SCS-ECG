function n = test_detector()
%TEST_DETECTOR Detected heart rate is close to the generated one.
cfg = config();
[s, ~] = generate_ecg(10, 75, "normal", cfg);
beats = detect_qrs(s, cfg);

assert(beats.n > 0, 'no beats detected');
hr = median(beats.HR);
assert(abs(hr - 75) < 10, sprintf('HR %.1f bpm is far from 75', hr));
n = 2;
end
