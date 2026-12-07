function n = test_supervisor()
%TEST_SUPERVISOR Watchdog, stale data and the start-up self-test
%   (SR-01, SR-05, SR-12, FR-18).
cfg = config();
n = 0;

% ---- healthy ticks produce no fault ------------------------------------
[sup, faults] = supervisor_step([], 0, 0, cfg);
assert(isempty(faults), 'fault on the first tick');
[sup, faults] = supervisor_step(sup, cfg.tick_s, cfg.tick_s, cfg);
assert(isempty(faults), 'fault while the loop is healthy');
n = n + 2;

% ---- a blocked loop is a stall when control returns --------------------
[sup, faults] = supervisor_step(sup, cfg.tick_s + cfg.watchdog_timeout + 0.5, ...
    cfg.tick_s + cfg.watchdog_timeout + 0.5, cfg);
assert(any(faults == "stall"), 'watchdog did not detect the stall (SR-05)');
assert(sup.stallCount == 1 && sup.maxGap > cfg.watchdog_timeout, ...
    'stall not counted or gap not measured');
n = n + 2;

% ---- stale data is NO SIGNAL, never a live display ---------------------
[sup2, faults] = supervisor_step([], 100, 100, cfg);
[sup2, faults] = supervisor_step(sup2, 100 + cfg.stale_timeout - 0.5, 100, cfg);
assert(~any(faults == "no_signal"), 'stale data flagged too early');
[sup2, faults] = supervisor_step(sup2, 100 + cfg.stale_timeout + 0.5, 100, cfg);
assert(any(faults == "no_signal"), 'stale data not flagged (SR-01)');
n = n + 2;

% ---- the fault reaches the alarm manager as a technical alarm ----------
st = alarm_init();
[st, ~] = alarm_fault(st, faults, cfg, 200);
assert(st.active && st.cause == "no_signal" && st.priority == cfg.prio_no_signal, ...
    'NO SIGNAL did not become a technical alarm');
n = n + 1;

% ---- self-test ---------------------------------------------------------
res = self_test(cfg, 'Interactive', false);
assert(res.passed && res.critical, 'self-test failed on a valid configuration');
assert(numel(res.checks) >= 3, 'self-test did not run its checks');
n = n + 2;

bad = cfg; bad.hr_low = 200;             % outside the absolute bounds (SR-03)
res = self_test(bad, 'Interactive', false);
assert(~res.critical, 'self-test accepted an invalid configuration (SR-12)');
n = n + 1;
end
