function n = test_access()
%TEST_ACCESS Role permissions of the monitor (FR-12, SR-04, SR-08).
n = 0;

phys = access_policy('physician');
assert(phys.canConfigureLimits && phys.canExport && phys.canRunScenario, ...
    'physician lost a permission');
assert(phys.showAck && phys.showEvents && phys.showAlarmDetail, ...
    'physician view is incomplete');

nur = access_policy('nurse');
assert(nur.showAck && nur.showEvents && nur.showAlarmDetail, ...
    'nurse cannot handle alarms');
assert(~nur.canConfigureLimits, 'nurse may change alarm limits (SR-04)');
assert(nur.canConfigureDisplay, 'nurse cannot change sweep or gain');

par = access_policy('paramedic');
assert(par.showAck && ~par.canExport && ~par.canConfigureLimits, ...
    'paramedic must be read-only apart from alarm handling (UC-09)');

for role = ["patient", "relative"]
    lay = access_policy(role);
    assert(~lay.hasControls, sprintf('%s got controls (SR-08)', role));
    assert(~lay.showAlarmDetail && ~lay.showEvents, ...
        sprintf('%s can see alarm details (SR-08)', role));
    assert(~lay.canExport && ~lay.canRunScenario && ~lay.canConfigureLimits, ...
        sprintf('%s can configure the monitor (SR-08)', role));
    assert(~lay.showRhythm, sprintf('%s sees the rhythm label (SR-08)', role));
end
n = n + 4;

% An unknown role is a programming error, not a silent default.
ok = true;
try
    access_policy('administrator');
catch
    ok = false;
end
assert(~ok, 'unknown role was accepted');
n = n + 1;
end
