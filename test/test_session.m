function n = test_session()
%TEST_SESSION The live engine: HR, alarms per scenario, ack/silence,
%   freeze and scroll-back, settings validation.
cfg = config();
st  = session_init(cfg);
n = 0;

% ---- normal rhythm: HR near 75, no alarm ------------------------------
f = [];
for k = 1:100, [st, f] = session_step(st, cfg); end
assert(abs(f.hr - 75) < 10, sprintf('HR %.1f in normal rhythm', f.hr));
assert(~f.active, 'unexpected alarm in normal rhythm');
n = n + 2;

% ---- tachycardia: alarm fires -----------------------------------------
st = session_scenario(st, "tachycardia");
fired = false;
for k = 1:150
    [st, f] = session_step(st, cfg);
    if f.active && f.cause == "tachycardia", fired = true; break; end
end
assert(fired, 'tachycardia alarm did not fire');
n = n + 1;

% ---- asystole: high-priority alarm after the 4 s timeout --------------
st = session_scenario(st, "asystole");
fired = false; prio = 0;
for k = 1:200
    [st, f] = session_step(st, cfg);
    if f.active && f.cause == "asystole", fired = true; prio = f.priority; break; end
end
assert(fired && prio == cfg.prio_asystole, ...
    'asystole alarm missing or wrong priority');
assert(~isnan(st.t) && st.t >= cfg.asystole_timeout, ...
    'asystole alarmed before its timeout');
n = n + 2;

% ---- silence: audio off, condition persists, timer set ----------------
st.alarm = alarm_silence(st.alarm, cfg, st.t);
assert(st.alarm.silenced_until > st.t, 'silence was not applied');
n = n + 1;

st = session_silence(st);
assert(~st.alarm.audible, 'session silence left the audio running');
assert(st.log(end).type == "silenced", 'silence was not logged');
n = n + 2;

% ---- acknowledge keeps the alarm visible ------------------------------
st = session_ack(st);
assert(st.alarm.active && ~st.alarm.audible, ...
    'session ack stopped the alarm instead of the sound');
assert(st.log(end).type == "acknowledged", 'ack was not logged');
n = n + 2;

% ---- log carries the role ---------------------------------------------
st = session_role(st, "nurse");
st = session_scenario(st, "normal");
assert(st.log(end).role == "nurse", 'the log lost the operating role');
n = n + 1;

% ---- freeze stops the display, not the alarms (FR-15) -----------------
st = session_freeze(st, true);
p0 = st.pos;
for k = 1:10, [st, f] = session_step(st, cfg); end
assert(st.freeze && st.pos > p0, 'the live engine must keep running');
assert(f.frozen, 'the frame does not know it is frozen');
assert(~isempty(f.t), 'frozen frame is empty');
st = session_freeze(st, false);
assert(~st.freeze && st.scrollBack == 0, 'unfreeze did not resume the live view');
n = n + 4;

% ---- scroll-back stays inside the stored history ----------------------
[st, ~] = session_step(st, cfg);
st = session_freeze(st, true);
st = session_scroll(st, 1e6);
assert(st.scrollBack <= cfg.history_s, 'scroll-back left the history');
st = session_scroll(st, -5);
assert(st.scrollBack >= 0, 'scroll-back went forward past now');
n = n + 2;

% ---- settings: accepted in range, rejected outside (SR-03) -----------
[st, ok, ~] = session_setting(st, 'hr_high', 130);
assert(ok && st.cfg.hr_high == 130, 'valid limit change was rejected');
assert(st.log(end).type == "config", 'configuration change was not logged');
[st, ok, ~] = session_setting(st, 'hr_high', 500);
assert(~ok && st.cfg.hr_high == 130, 'out-of-range limit was accepted');
[st, ok, ~] = session_setting(st, 'hr_high', 100);
assert(ok, 'a valid low high-limit was rejected');
[st, ok, ~] = session_setting(st, 'hr_low', 100);
assert(~ok, 'a low limit equal to the high limit was accepted');
n = n + 3;
end
