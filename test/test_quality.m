function n = test_quality()
%TEST_QUALITY Flat and saturated segments are LEAD_OFF, normal is GOOD.
cfg = config();

[s, ~] = generate_ecg(5, 75, "normal", cfg);
assert(signal_quality(s.ecg, cfg) == "GOOD", 'normal signal not GOOD');

[sf, ~] = generate_ecg(5, 75, "lead_off", cfg);
assert(signal_quality(sf.ecg, cfg) == "LEAD_OFF", 'flat signal not LEAD_OFF');

xs = 5*ones(1000,1);
assert(signal_quality(xs, cfg) == "LEAD_OFF", 'saturated signal not LEAD_OFF');

% 0.5 mV of 50 Hz contamination on a normal trace must be flagged POOR.
t = (0:1/cfg.fs:5-1/cfg.fs)';
xm = 0.5*sin(2*pi*50*t) + 0.2*randn(size(t));
assert(signal_quality(xm, cfg) == "POOR", 'mains contamination not flagged');
n = 4;
end
