function n = test_traceability()
%TEST_TRACEABILITY Every requirement is cited by code or a test, or is on a
%   short, explicit list of document-only items (NFR-07, issue #9).
%   This does not prove a test is good; it proves none was forgotten when the
%   requirement list changed, which is what a traceability matrix is for.
root = fileparts(fileparts(mfilename('fullpath')));
n = 0;

ids = [ compose("FR-%02d", 1:20), compose("NFR-%02d", 1:8), compose("SR-%02d", 1:13) ];

% Requirements verified by inspection or analysis only, with the reason.
% Anything else must be cited somewhere in src/ or test/.
inspectionOnly = [ ...
    "FR-16",  ... % PR/QRS/QT intervals: priority "could", not implemented
    "FR-20",  ... % forecasting: issue #7, defined in section 7.6
    "NFR-03", ... % no paid toolboxes: verified by INSTALL inspection
    "NFR-04", ... % usability without training: demonstration/observation
    "NFR-06"];    % modular interfaces: architecture review

files = [dir(fullfile(root, 'src', '**', '*.m')); dir(fullfile(root, 'test', '*.m'))];
text = "";
for k = 1:numel(files)
    text = text + " " + string(fileread(fullfile(files(k).folder, files(k).name)));
end

missing = strings(0,1);
for id = ids
    if ~contains(text, id) && ~any(inspectionOnly == id)
        missing(end+1) = id; %#ok<AGROW>
    end
end
assert(isempty(missing), ...
    'requirements cited neither by code nor by a test: %s', ...
    strjoin(cellstr(missing), ', '));
n = n + 1;

% The inspection list must not grow silently: it is a decision, not an
% escape hatch. Five entries today; changing it needs a reason in the diff.
assert(numel(inspectionOnly) <= 5, ...
    'the inspection-only list grew; justify each addition in the appendix');
n = n + 1;

% A test file exists for every requirement family the matrix claims.
for name = ["test_alarm_state", "test_audio", "test_access", "test_wall", ...
            "test_supervisor", "test_eventlog", "test_mitbih", ...
            "test_lead_selection", "test_demo_patients"]
    assert(isfile(fullfile(root, 'test', name + ".m")), ...
        'matrix cites %s but the file is missing', name);
end
n = n + 1;
end
