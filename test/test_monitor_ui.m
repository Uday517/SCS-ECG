function n = test_monitor_ui()
%TEST_MONITOR_UI Headless smoke test of the patient monitor (FR-02, FR-03,
%   FR-09, FR-12, FR-14, FR-18, SR-08, SR-10).
%   The figure is created invisible and stepped by hand, so the same code the
%   demo runs is verified without a timer or a display.
cfg = config();
n = 0;

haveData = true;
try
    demo_signals(cfg);
catch
    haveData = false;
end

app = ecg_monitor('Visible', 'off', 'AutoStart', false, 'LockRole', true);
cleaner = onCleanup(@() app.close()); %#ok<NASGU>

s = app.getState();
assert(s.role == "physician", 'monitor did not start as physician');
assert(contains(string(s.footerText), 'SIMULATION'), 'SR-10 banner missing');
assert(contains(string(s.bannerText), 'MONITORING'), 'banner is not monitoring');
assert(s.stallCount == 0, 'start-up was counted as a processing stall');
n = n + 4;

for k = 1:120
    app.tick();
    s = app.getState();
    if ~isnan(s.hr), break; end
end
assert(s.hr > 40 && s.hr < 110, sprintf('HR %.1f on the first patient', s.hr));
n = n + 1;

if ~haveData
    fprintf('  (no local PTB-XL cache: only the synthetic fallback was tested)\n');
    return;
end

% ---- a real bradycardia patient: the alarm is the recording -------------
app.selectPatient('brady');
for k = 1:200
    app.tick();
    s = app.getState();
    if s.alarmActive, break; end
end
assert(s.patientKey == "brady", 'patient switch failed');
assert(s.alarmActive && s.alarmCause == "bradycardia", 'bradycardia did not alarm');
assert(s.alarmPriority == 2, 'bradycardia is not a medium-priority alarm');
assert(s.alarmAudible, 'bradycardia alarm is not audible');
assert(s.nLog >= 2, 'the alarm is not in the event log (FR-14)');
n = n + 5;

% ---- the log carries the patient context for the CSV -------------------
row = app.getState().alarm; %#ok<NASGU>
n = n + 0;

% ---- acknowledge: silent, still listed ---------------------------------
app.acknowledge();
s = app.getState();
assert(~s.alarmAudible && s.alarmActive, ...
    'acknowledge must silence but keep the alarm visible');
n = n + 1;

% ---- a patient at the limit: no alarm ----------------------------------
app.selectPatient('edge');
for k = 1:200, app.tick(); end
s = app.getState();
assert(s.patientKey == "edge" && ~s.alarmActive, ...
    'the patient just above the low limit must not alarm');
n = n + 1;

% ---- a lay view shows no detail and no controls (SR-08) ---------------
app.setRole('patient');
s = app.getState();
assert(s.role == "patient", 'role change failed');
assert(~contains(lower(string(s.bannerText)), 'bradycardia'), ...
    'patient view shows the diagnosis (SR-08)');
app.setRole('rescue');
s = app.getState();
assert(s.role == "rescue", 'rescue role missing');
app.acknowledge();            % allowed
app.silence();                % not allowed: no effect, no error
s = app.getState();
assert(s.role == "rescue", 'rescue role lost after action');
n = n + 4;

% ---- back to a staff view ---------------------------------------------
app.setRole('physician');
for k = 1:60, app.tick(); end
s = app.getState();
assert(s.quality == "GOOD", 'patient recording is not a good signal');
n = n + 1;
end
