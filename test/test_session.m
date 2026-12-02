function n = test_session()
%TEST_SESSION The live engine: HR, alarms per scenario, silence.
cfg = config();
st  = session_init(cfg);

% normal rhythm: HR near 75, no alarm
f = [];
for k = 1:100, [st, f] = session_step(st, cfg); end
assert(abs(f.hr - 75) < 10, sprintf('HR %.1f in normal rhythm', f.hr));
assert(~f.active, 'unexpected alarm in normal rhythm');
n = 2;

% tachycardia: alarm fires within 3 s
st = session_scenario(st, "tachycardia");
fired = false;
for k = 1:150
    [st, f] = session_step(st, cfg);
    if f.active && f.cause == "tachycardia", fired = true; break; end
end
assert(fired, 'tachycardia alarm did not fire');
n = n + 1;

% asystole: high-priority alarm after the 4 s timeout
st = session_scenario(st, "asystole");
fired = false; prio = 0;
for k = 1:200
    [st, f] = session_step(st, cfg);
    if f.active && f.cause == "asystole", fired = true; prio = f.priority; break; end
end
assert(fired && prio == 1, 'asystole alarm missing or wrong priority');
n = n + 1;

% silence: audio off, condition persists, timer set
st.alarm = alarm_silence(st.alarm, cfg, st.t);
assert(st.alarm.silenced_until > st.t, 'silence was not applied');
n = n + 1;
end
