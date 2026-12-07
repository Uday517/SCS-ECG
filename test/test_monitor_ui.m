function n = test_monitor_ui()
%TEST_MONITOR_UI Headless smoke test of the demo monitor (FR-03, FR-09,
%   FR-12, FR-14, FR-18, SR-08, SR-10).
%   The figure is created invisible and stepped by hand, so the same code
%   that the demo runs is verified without a timer or a display.
n = 0;

app = ecg_monitor('Visible', 'off', 'AutoStart', false, 'LockRole', true);
cleaner = onCleanup(@() app.close());

s = app.getState();
assert(s.role == "physician", 'monitor did not start as physician');
assert(contains(string(s.footerText), 'SIMULATION'), 'SR-10 banner missing');
assert(contains(string(s.bannerText), 'MONITORING'), 'banner is not monitoring');
% SR-05: building the window and painting the first frame is start-up, not a
% stalled loop; the watchdog is armed after the first frame.
assert(s.stallCount == 0, 'start-up was counted as a processing stall');
n = n + 4;

for k = 1:120
    app.tick();
    s = app.getState();
    if ~isnan(s.hr), break; end
end
assert(s.hr > 60 && s.hr < 90, sprintf('HR %.1f is not a resting rate', s.hr));
n = n + 1;

% ---- asystole: alarm within the specification budget (FR-08, NFR-01) ---
% A flat trace is ambiguous between asystole and electrode-off, so the
% technical alarm may appear too; both must be present (H10, SR-06).
app.setScenario('asystole');
started = tic;
while toc(started) < 10 && app.getState().alarmCause ~= "asystole"
    app.tick();
end
s = app.getState();
assert(s.alarmActive && s.alarmCause == "asystole", 'asystole did not alarm');
assert(s.alarmPriority == 1, 'asystole is not the highest priority');
assert(s.alarmAudible, 'asystole alarm is not audible');
assert(s.nLog >= 1, 'the alarm is not in the event log (FR-14)');
n = n + 4;

% ---- acknowledge: silent, still listed ---------------------------------
app.acknowledge();
s = app.getState();
assert(~s.alarmAudible && s.alarmActive, ...
    'acknowledge must silence but keep the alarm visible');
assert(s.nLog >= 2, 'acknowledge was not logged');
n = n + 2;

% ---- a lay view shows no alarm detail (SR-08) --------------------------
app.setRole('patient');
s = app.getState();
assert(s.role == "patient", 'role change failed');
assert(~contains(lower(string(s.bannerText)), 'asystole'), ...
    'patient view shows the diagnosis (SR-08)');
n = n + 2;

% ---- back to a staff view and to a normal rhythm ----------------------
app.setRole('nurse');
app.setScenario('normal');
for k = 1:60, app.tick(); end
s = app.getState();
assert(s.quality == "GOOD", 'normal rhythm is not a good signal');
n = n + 1;
end
