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

required = {'Signal_Toolbox'};
for k = 1:numel(required)
    if ~license('test', required{k})
        error('setup:missingToolbox', ...
            'Required toolbox missing: %s. See README "Requirements".', required{k});
    end
end

optional = {'Statistics_Toolbox', 'Deep_Learning_Toolbox'};
for k = 1:numel(optional)
    if ~license('test', optional{k})
        warning('setup:optionalToolbox', ...
            ['Optional toolbox missing: %s. ' ...
             'The baseline classifier will be used instead.'], optional{k});
    end
end

fprintf('Setup complete. Run "run_all_tests" to verify the skeleton.\n');
end
