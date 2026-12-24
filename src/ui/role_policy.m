function pol = role_policy(role)
%ROLE_POLICY  What each role may see and do (spec section 9, SR-08).
%   pol = ROLE_POLICY('physician' | 'nurse' | 'paramedic' | 'patient' | 'relative')
%
%   This is the ONLY place where role differences are defined. The UI reads
%   these flags and never hard-codes a role name, so SR-08 can be verified by
%   reading (and testing) this one file.
%
%   SR-08: patient and relative views have NO controls and NO alarm details,
%   i.e. every show* flag below is false for them.

role = lower(char(role));

pol = struct( ...
    'role',            role, ...
    'showAck',         false, ...   % acknowledge / silence buttons
    'showFreeze',      false, ...   % freeze button (FR-15)
    'showScroll',      false, ...   % scroll-back slider (FR-15)
    'showScenario',    false, ...   % simulation scenario buttons
    'showEvents',      false, ...   % event list panel
    'showAlarmDetail', false, ...   % alarm cause / priority / rhythm text
    'showRhythm',      false, ...
    'showGrid',        false, ...   % ECG grid + axis labels
    'hrFont',          40, ...
    'bannerFont',      18, ...
    'vitalsH',         64);

switch role
    case 'physician'
        pol.showAck = true;  pol.showFreeze = true;  pol.showScroll = true;
        pol.showScenario = true; pol.showEvents = true;
        pol.showAlarmDetail = true; pol.showRhythm = true; pol.showGrid = true;

    case 'nurse'
        pol.showAck = true;  pol.showFreeze = true;  pol.showScroll = true;
        pol.showScenario = false; pol.showEvents = true; % UC-08, SR-04
        pol.showAlarmDetail = true; pol.showRhythm = true; pol.showGrid = true;

    case 'paramedic'            % large, glanceable, no history / event list
        pol.showAck = true;  pol.showFreeze = true;
        pol.showAlarmDetail = true; pol.showRhythm = true; pol.showGrid = true;
        pol.hrFont = 52; pol.bannerFont = 24; pol.vitalsH = 80;

    case 'patient'              % calm display, nothing to press
        pol.hrFont = 56; pol.vitalsH = 88;

    case 'relative'             % calm display, nothing to press
        pol.hrFont = 60; pol.vitalsH = 92;

    otherwise
        error('role_policy:unknownRole', 'Unknown role "%s".', role);
end

pol.hasControls = pol.showAck || pol.showFreeze || pol.showScroll || pol.showScenario;
end
