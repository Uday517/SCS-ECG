function n = test_config()
%TEST_CONFIG Defaults are in range and out-of-range values are rejected (SR-03).
cfg = config();
assert(cfg.hr_low == 50 && cfg.hr_high == 120, 'defaults changed');
n = 1;

bad = cfg; bad.hr_low = 200;
assert(throws(@() validate_config(bad)), 'invalid hr_low was accepted (SR-03)');
n = n + 1;

bad = cfg; bad.gain = 7;
assert(throws(@() validate_config(bad)), 'invalid gain was accepted');
n = n + 1;
end

function tf = throws(fn)
try
    fn();
    tf = false;
catch
    tf = true;
end
end
