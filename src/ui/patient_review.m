function r = patient_review(ecgId, cfg, T, S)
%PATIENT_REVIEW Everything the patient browser shows for one PTB-XL record.
%   R = PATIENT_REVIEW(ECGID, CFG, T, S) loads the record, runs the
%   deterministic chain on lead cfg.ptbxl_lead and collects the dataset's
%   cardiologist labels for comparison. No figure is involved, so the result
%   is testable headless (test_ptbxl), like SESSION_STEP for the monitor.
%
%       r.s         SignalSource struct of the analysis lead (LOAD_PTBXL)
%       r.info      record metadata (LOAD_PTBXL)
%       r.beats     DETECT_QRS output
%       r.rhythm    RHYTHM_RULES output: what the safety path concludes
%       r.advisory  CLASSIFY_ECG output, advisory only (SR-13)
%       r.voltage   peak-to-peak of the analysed lead [mV]
%       r.lowVoltage true when the record is below cfg.low_voltage_mv, i.e.
%                   when the detector's absolute floor may miss beats
%                   (issue #4; measured: 0.63 mV p-p -> 3 of 11 beats)
%       r.findings  table, most likely first: code, likelihood [%],
%                   description, diagnostic_class
%
%   The dataset labels are shown beside the analysis, never fed into it:
%   the alarm path stays deterministic (SR-11, SR-13).
%
%   T and S are the tables from PTBXL_METADATA and PTBXL_STATEMENTS; pass
%   them to avoid re-reading the files for every patient. The record must be
%   on disk (FETCH_PTBXL).
%
%   See also PATIENT_BROWSER, LOAD_PTBXL.

if nargin < 2 || isempty(cfg), cfg = config(); end
if nargin < 3 || isempty(T),   T = ptbxl_metadata(cfg); end
if nargin < 4 || isempty(S),   S = ptbxl_statements(cfg); end

[r.s, r.info] = load_ptbxl(ecgId, cfg, T);
r.beats    = detect_qrs(r.s, cfg);
r.rhythm   = rhythm_rules(r.beats, cfg, r.s.t(end));
r.advisory = classify_ecg(r.s, cfg);
r.voltage  = max(r.s.ecg) - min(r.s.ecg);
r.lowVoltage = r.voltage < cfg.low_voltage_mv;
r.findings = findings(r.info, S);
end

% ----------------------------------------------------------------------
function F = findings(info, S)
% scp_codes is a Python-style dict, e.g. "{'NORM': 80.0, 'SBRAD': 0.0}":
% statement code -> likelihood in percent (0 = stated without likelihood).
code = strings(0,1);
lik  = zeros(0,1);
if isfield(info, 'scp_codes')
    tok  = regexp(char(info.scp_codes), '''([A-Z0-9_]+)'':\s*([0-9.]+)', 'tokens');
    code = string(cellfun(@(c) c{1}, tok, 'UniformOutput', false))';
    lik  = cellfun(@(c) str2double(c{2}), tok)';
end

desc  = repmat("", numel(code), 1);
klass = repmat("", numel(code), 1);
for k = 1:numel(code)
    row = find(S.code == code(k), 1);
    if ~isempty(row)
        desc(k)  = S.description(row);
        klass(k) = S.diagnostic_class(row);
    end
end

F = table(code, lik, desc, klass, 'VariableNames', ...
          {'code', 'likelihood', 'description', 'diagnostic_class'});
F = sortrows(F, 'likelihood', 'descend');
end
