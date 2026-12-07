function pol = access_policy(role)
%ACCESS_POLICY What the demo monitor lets a role do (SR-04, SR-08).
%   POL = ACCESS_POLICY(ROLE) extends ROLE_POLICY with the flags this
%   application needs: settings, export, log detail and the simulation
%   harness. ROLE_POLICY stays the view description; this file is the single
%   place where the demo turns a role into permissions, so the rule is
%   readable and testable in one file (SR-04, SR-08).
%
%   Safety-relevant rules:
%     patient / relative  no controls at all, no alarm details (SR-08)
%     nurse               acknowledge, silence, scroll, display settings;
%                         alarm limits only inside the physician range
%     paramedic           acknowledge and silence, no configuration (UC-09)
%     physician           everything, including alarm limits (SR-04)
%
%   See also ROLE_POLICY.

pol = role_policy(role);

switch pol.role
    case 'physician'
        pol.canConfigureLimits  = true;
        pol.canConfigureDisplay = true;
        pol.canExport           = true;
        pol.canRunScenario      = true;

    case 'nurse'
        pol.canConfigureLimits  = false;   % only the physician sets limits
        pol.canConfigureDisplay = true;
        pol.canExport           = true;
        pol.canRunScenario      = true;    % simulation harness (UC-08)

    case 'paramedic'
        pol.canConfigureLimits  = false;
        pol.canConfigureDisplay = false;
        pol.canExport           = false;
        pol.canRunScenario      = false;

    otherwise                          % patient, relative
        pol.canConfigureLimits  = false;
        pol.canConfigureDisplay = false;
        pol.canExport           = false;
        pol.canRunScenario      = false;
end

% SR-08: these two can never be true for a non-staff view.
if ~pol.showAlarmDetail
    pol.canConfigureLimits  = false;
    pol.canConfigureDisplay = false;
    pol.canExport           = false;
    pol.canRunScenario      = false;
end
end
