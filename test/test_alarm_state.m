function n = test_alarm_state()
%TEST_ALARM_STATE The alarm state machine of Design Specification 9.2.
%   Raise, acknowledge, silence with re-raise, the clear delay, technical
%   lead-off and the rule that lead-off never masks asystole (SR-06, H10).
cfg = config();
n = 0;

asy = struct('label', "asystole", 'asystole', true, 'vf', false, ...
             'hr', NaN, 'quality', "GOOD");
nrm = struct('label', "normal", 'asystole', false, 'vf', false, ...
             'hr', 75, 'quality', "GOOD");

% ---- raise -------------------------------------------------------------
st = alarm_init();
[st, ev] = alarm_update(st, asy, cfg, 10);
assert(st.active && st.priority == cfg.prio_asystole && st.audible, ...
    'asystole did not raise the highest priority alarm');
assert(numel(ev) == 1 && ev{1}.kind == "raised", 'missing raised event');
n = n + 1;

% ---- acknowledge: audio off, visual stays ------------------------------
[st, ev] = alarm_ack(st, 11, "nurse");
assert(st.active && ~st.audible, 'acknowledge did not stop the audio');
assert(st.acknowledged && ev{1}.kind == "acknowledged" && ev{1}.role == "nurse", ...
    'acknowledge event or role missing');
[st, ev] = alarm_update(st, asy, cfg, 20);
assert(st.active && ~st.audible && isempty(ev), ...
    'acknowledged alarm must stay visible and silent while true');
n = n + 2;

% ---- clear delay: false for 3 s ---------------------------------------
[st, ~] = alarm_update(st, nrm, cfg, 21);
assert(st.active, 'alarm cleared before the clear delay elapsed');
[st, ev] = alarm_update(st, nrm, cfg, 21 + cfg.clear_delay + 0.1);
assert(~st.active && any(cellfun(@(e) e.kind == "cleared", ev)), ...
    'alarm did not clear after the clear delay');
n = n + 2;

% ---- silence: audio returns when the condition persists ----------------
st = alarm_init();
[st, ~] = alarm_update(st, asy, cfg, 10);
[st, ev] = alarm_silence(st, cfg, 10, "nurse");
assert(~st.audible && ev{1}.kind == "silenced", 'silence did not stop audio');
[st, ~] = alarm_update(st, asy, cfg, 10 + cfg.silence_time - 1);
assert(~st.audible, 'audio returned before the silence expired');
[st, ev] = alarm_update(st, asy, cfg, 10 + cfg.silence_time + 1);
assert(st.audible && any(cellfun(@(e) e.kind == "reraised", ev)), ...
    'silenced alarm did not re-raise itself (FR-10)');
n = n + 3;

% ---- lead-off: technical alarm only after its timeout -----------------
lo = struct('label', "unknown", 'asystole', false, 'vf', false, ...
            'hr', NaN, 'quality', "LEAD_OFF");
st = alarm_init();
[st, ~] = alarm_update(st, lo, cfg, 100);
assert(~st.active, 'lead-off alarmed immediately');
[st, ~] = alarm_update(st, lo, cfg, 100 + cfg.lead_off_timeout - 0.1);
assert(~st.active, 'lead-off alarmed before its timeout');
[st, ~] = alarm_update(st, lo, cfg, 100 + cfg.lead_off_timeout + 0.1);
assert(st.active && st.cause == "lead_off" && st.priority == cfg.prio_lead_off, ...
    'lead-off did not raise the technical alarm (UC-07)');
n = n + 3;

% ---- H10, SR-06: lead-off never masks or delays asystole --------------
ays = lo; ays.asystole = true;
[st, ~] = alarm_update(st, ays, cfg, 200);
assert(st.priority == cfg.prio_asystole, ...
    'lead-off masked the asystole alarm (SR-06)');
assert(numel(st.alarms) == 2, 'the technical alarm was dropped');
n = n + 2;

% ---- FR-07: rate limits, and FR-11: not on an unusable signal ---------
tach = nrm; tach.hr = 150;
st = alarm_init();
[st, ~] = alarm_update(st, tach, cfg, 10);
assert(st.active && st.cause == "tachycardia", 'tachycardia not alarmed');
brad = nrm; brad.hr = 40;
[st, ~] = alarm_update(st, brad, cfg, 20);
assert(st.cause == "bradycardia", 'bradycardia not alarmed');
tach.quality = "POOR";
st = alarm_init();
[st, ~] = alarm_update(st, tach, cfg, 30);
assert(~st.active, 'rate alarm raised on an unusable signal (FR-11)');
n = n + 3;

% ---- SR-02: priorities cannot be disabled or lowered -----------------
bad = cfg; bad.prio_asystole = 2;
assert(throws(@() validate_config(bad)), 'asystole priority was made configurable');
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
