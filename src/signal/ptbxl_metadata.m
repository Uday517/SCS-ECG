function T = ptbxl_metadata(cfg)
%PTBXL_METADATA Read ptbxl_database.csv from cfg.ptbxl_root.
%   T = PTBXL_METADATA(CFG) returns one row per record: ecg_id, patient_id,
%   scp_codes, strat_fold, filename_lr, filename_hr and the annotators'
%   quality flags. Text columns are strings.
%
%   strat_fold is patient-respecting: 1-8 train, 9 validation, 10 test
%   (data/README.md). Never split by ecg_id.
%
%   See also FETCH_PTBXL, LOAD_PTBXL.

if nargin < 1 || isempty(cfg), cfg = config(); end

csv = fullfile(cfg.ptbxl_root, "ptbxl_database.csv");
if ~isfile(csv)
    error('signal:ptbxlMissing', ...
        'PTB-XL metadata not found at %s. Run fetch_ptbxl first (data/README.md).', csv);
end

opts = detectImportOptions(csv);
opts.Encoding = 'UTF-8';
textCols = intersect(["report" "scp_codes" "heart_axis" "device" ...
    "recording_date" "baseline_drift" "static_noise" "burst_noise" ...
    "electrodes_problems" "extra_beats" "pacemaker" ...
    "filename_lr" "filename_hr"], string(opts.VariableNames));
opts = setvartype(opts, cellstr(textCols), 'string');
T = readtable(csv, opts);
end
