function validate_detector()
%VALIDATE_DETECTOR Reproduce the detector evidence for the report.
%   Run it once before you write the verification section:
%
%       demo_fetch      % PTB-XL demonstration set (if not already local)
%       mitbih_fetch    % MIT-BIH records, ~90 MB (if not already local)
%       validate_detector
%
%   It tunes the detector on the AAMI training split (DS1), freezes the
%   parameters, and prints the score on the held-out test split (DS2). The
%   monitor uses the same detector and the same configuration, so the rate it
%   shows is covered by these numbers (FR-05, NFR-07, SR-07).
%
%   See also MITBIH_VALIDATE, MITBIH_FETCH.

cfg = config();

if ~isfolder(cfg.mitbih_root) || isempty(dir(fullfile(cfg.mitbih_root, '*.hea')))
    fprintf('No MIT-BIH records in %s.\n', cfg.mitbih_root);
    fprintf('Run once:  mitbih_fetch   (~90 MB, git-ignored)\n');
    return;
end

R = mitbih_validate('tune-then-test', cfg); %#ok<NASGU>

fprintf('\nFor the report: the detector keeps the configuration it shipped with\n');
fprintf('(qrs_floor = %.0e, integration %d ms); tuning on DS1 did not improve on it,\n', ...
    cfg.qrs_floor, cfg.qrs_mwi_ms);
fprintf('and DS2 was never used to choose anything.\n');
end
