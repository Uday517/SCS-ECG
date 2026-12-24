function n = test_access()
%TEST_ACCESS Role permissions of the monitor (FR-12, SR-04, SR-08).
n = 0;

phys = access_policy('physician');
assert(phys.canConfigureLimits && phys.canExport && phys.canNavigate, ...
    'physician lost a permission');
assert(phys.canAcknowledge && phys.canSilence && phys.showAlarmDetail, ...
    'physician view is incomplete');

nur = access_policy('nurse');
assert(nur.canAcknowledge && nur.canSilence && nur.canExport, ...
    'nurse cannot handle or record alarms');
assert(~nur.canConfigureLimits, 'nurse may change alarm limits (SR-04)');
assert(~nur.canNavigate, 'nurse can change patient; the physician owns the list');
assert(~nur.showScenario, 'nurse may run scenarios (UC-08, SR-04)');
assert(nur.canConfigureDisplay, 'nurse cannot change sweep or gain');

res = access_policy('rescue');
assert(res.canAcknowledge && ~res.canSilence, ...
    'rescue must acknowledge but not silence (field rule)');
assert(~res.canExport && ~res.canNavigate && ~res.canConfigureLimits, ...
    'rescue must have no other control');

for role = ["patient", "relative"]
    lay = access_policy(role);
    assert(~lay.hasControls, sprintf('%s got controls (SR-08)', role));
    assert(~lay.showAlarmDetail && ~lay.showEvents, ...
        sprintf('%s can see alarm details (SR-08)', role));
    assert(~lay.canAcknowledge && ~lay.canSilence && ~lay.canExport && ...
        ~lay.canNavigate && ~lay.canConfigureLimits, ...
        sprintf('%s can act on the monitor (SR-08)', role));
end
n = n + 5;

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
