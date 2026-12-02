function n = test_quality()
%TEST_QUALITY Flat and saturated segments are LEAD_OFF, normal is GOOD.
cfg = config();

[s, ~] = generate_ecg(5, 75, "normal", cfg);
assert(signal_quality(s.ecg, cfg) == "GOOD", 'normal signal not GOOD');

[sf, ~] = generate_ecg(5, 75, "lead_off", cfg);
assert(signal_quality(sf.ecg, cfg) == "LEAD_OFF", 'flat signal not LEAD_OFF');

xs = 5*ones(1000,1);
assert(signal_quality(xs, cfg) == "LEAD_OFF", 'saturated signal not LEAD_OFF');
n = 3;
end
