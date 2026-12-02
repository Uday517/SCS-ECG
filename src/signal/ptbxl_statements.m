function S = ptbxl_statements(cfg)
%PTBXL_STATEMENTS The SCP-ECG statements used by PTB-XL, with descriptions.
%   S = PTBXL_STATEMENTS(CFG) reads scp_statements.csv from cfg.ptbxl_root
%   and returns a table with one row per statement:
%       code              e.g. "AFIB"
%       description       e.g. "atrial fibrillation"
%       diagnostic_class  NORM | MI | STTC | CD | HYP, or "" for form and
%                         rhythm statements
%   If the file is missing the table is empty, so a viewer still works
%   without descriptions. Run FETCH_PTBXL to download it.
%
%   See also PTBXL_METADATA, PATIENT_REVIEW.

if nargin < 1 || isempty(cfg), cfg = config(); end

S = table(strings(0,1), strings(0,1), strings(0,1), ...
          'VariableNames', {'code', 'description', 'diagnostic_class'});
csv = fullfile(cfg.ptbxl_root, "scp_statements.csv");
if ~isfile(csv)
    return;
end

opts = detectImportOptions(csv, 'VariableNamingRule', 'preserve');
opts.Encoding = 'UTF-8';
opts = setvartype(opts, 'string');
raw  = readtable(csv, opts);

% The first column (the statement code) has no header in the file.
code  = raw{:, 1};
desc  = raw.description;
klass = raw.diagnostic_class;
desc(ismissing(desc))   = "";
klass(ismissing(klass)) = "";
S = table(code, desc, klass, ...
          'VariableNames', {'code', 'description', 'diagnostic_class'});
end
