function setup()
%SETUP Add project paths and check the environment.
%   Run once per MATLAB session:  >> setup
%
%   Checks the release, adds src/ and test/ to the path, and verifies that
%   the required toolbox is licensed. Fails loudly rather than crashing
%   in the middle of a demo.

root = fileparts(mfilename('fullpath'));
addpath(genpath(fullfile(root, 'src')));
addpath(fullfile(root, 'test'));

fprintf('MATLAB %s on %s\n', version, computer);

% A campus licence covers toolboxes that are not installed, so check both:
% the licence feature name and the installed product (ver).
required = {'Signal_Toolbox', 'signal', 'Signal Processing Toolbox'};
for k = 1:size(required, 1)
    if ~license('test', required{k,1}) || isempty(ver(required{k,2}))
        error('setup:missingToolbox', ...
            ['Required toolbox missing: %s. Install it from the Add-On ' ...
             'Explorer (Home > Add-Ons). See README "Install".'], required{k,3});
    end
end

optional = {'Statistics_Toolbox', 'Deep_Learning_Toolbox'};
for k = 1:numel(optional)
    if ~hasToolbox(optional{k})
        warning('setup:optionalToolbox', ...
            ['Optional toolbox missing: %s. ' ...
             'The baseline classifier will be used instead.'], optional{k});
    end
end

fprintf('Setup complete. Run "run_all_tests" to verify the skeleton.\n');
end

% ----------------------------------------------------------------------
function tf = hasToolbox(name)
%HASTOOLBOX Licence check that tolerates legacy feature names.
%   Deep Learning Toolbox still licenses as 'Neural_Network_Toolbox' on many
%   campus licences, so testing the new name alone reports a false negative.
tf = license('test', name);
if ~tf && strcmp(name, 'Deep_Learning_Toolbox')
    tf = license('test', 'Neural_Network_Toolbox');
end
end
