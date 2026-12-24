function pol = access_policy(role)
%ACCESS_POLICY What each role may see and do (SR-04, SR-08, FR-12).
%   POL = ACCESS_POLICY(ROLE) with ROLE one of
%       physician  full clinical view, patient navigation, settings, export
%       nurse      monitor, acknowledge, silence, freeze, export
%       rescue     acknowledge only (field use, gloves, one hand)
%       patient    read-only plain-language view; relatives use the same
%                  screen, there is nothing else they can do
%
%   ROLE_POLICY stays the description of the five view styles; this file is
%   the single place that turns a role into permissions, so the rule can be
%   read and tested in one file (SR-04, SR-08).
%
%   Safety-relevant rules:
%     - only a physician or a nurse may change an alarm limit (SR-04)
%     - nobody may disable an alarm; acknowledge and silence only stop the
%       sound, and silence is time limited (SR-02)
%     - rescue acknowledges but does not silence: the sound must come back
%       on its own in the field
%     - a patient or relative sees no alarm detail, no dataset label and no
%       control at all (SR-08)
%
%   See also ROLE_POLICY.

role = lower(string(role));

switch role
    case "rescue"
        % Field role: same screen as the paramedic, one button.
        pol = role_policy('paramedic');
        pol.role = 'rescue';
        pol.canAcknowledge     = true;
        pol.canSilence         = false;
        pol.canNavigate        = false;
        pol.canConfigureLimits = false;
        pol.canConfigureDisplay = false;
        pol.canExport          = false;
        pol.canSeeDataset      = true;
        pol.showFreeze         = false;   % acknowledge only
        pol.showScroll         = false;

    case {"patient", "relative"}
        pol = role_policy('patient');
        pol.canAcknowledge     = false;
        pol.canSilence         = false;
        pol.canNavigate        = false;
        pol.canConfigureLimits = false;
        pol.canConfigureDisplay = false;
        pol.canExport          = false;
        pol.canSeeDataset      = false;

    case "nurse"
        pol = role_policy('nurse');
        pol.canAcknowledge     = true;
        pol.canSilence         = true;
        pol.canNavigate        = false;   % the physician owns the patient list
        pol.canConfigureLimits = false;   % only inside the physician range
        pol.canConfigureDisplay = true;
        pol.canExport          = true;    % the log, with the alarm context
        pol.canSeeDataset      = true;

    case "physician"
        pol = role_policy('physician');
        pol.canAcknowledge     = true;
        pol.canSilence         = true;
        pol.canNavigate        = true;
        pol.canConfigureLimits = true;
        pol.canConfigureDisplay = true;
        pol.canExport          = true;
        pol.canSeeDataset      = true;

    otherwise
        error('access:unknownRole', 'Unknown role "%s".', role);
end

% SR-08: a view without alarm detail cannot carry any control either.
if ~pol.showAlarmDetail
    pol.canAcknowledge      = false;
    pol.canSilence          = false;
    pol.canNavigate         = false;
    pol.canConfigureLimits  = false;
    pol.canConfigureDisplay = false;
    pol.canExport           = false;
end
end
