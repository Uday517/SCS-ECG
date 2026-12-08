function [s, info] = load_ptbxl(ecgId, cfg, T, leadOpt)
%LOAD_PTBXL One PTB-XL patient record as a signal source (FR-02, UC-08 alt. 3a).
%   [S, INFO] = LOAD_PTBXL(ECGID, CFG)
%   [S, INFO] = LOAD_PTBXL(ECGID, CFG, T) uses the metadata table T from
%   PTBXL_METADATA instead of re-reading it (for viewers that load many records).
%   [S, INFO] = LOAD_PTBXL(..., 'auto') chooses the analysis lead with
%   PICK_LEAD instead of using cfg.ptbxl_lead; INFO then reports the chosen
%   lead and the candidates it considered (leadAuto, leadTable).
%
%   S is the frozen SignalSource -> Processing payload, the same struct that
%   GENERATE_ECG returns, so the record can replace the generator anywhere:
%       t        time vector [s], column, starting at 0
%       ecg      lead cfg.ptbxl_lead [mV], resampled to cfg.fs
%       quality  string array, GOOD | POOR | LEAD_OFF
%
%   INFO carries the record's metadata from ptbxl_database.csv (ecg_id,
%   patient_id, age, sex, scp_codes, strat_fold, annotators' quality flags)
%   plus file, fs_record and lead. Diagnostic labels are for the advisory
%   classifier only and never reach the alarm path (SR-11, SR-13).
%
%   A recording has no live quality channel, so the record is labelled with
%   the same deterministic check the processing uses (SIGNAL_QUALITY, SR-06).
%
%   Run FETCH_PTBXL(ECGID) first; the data is never committed.
%
%   Example:
%       fetch_ptbxl(1);
%       [s, info] = load_ptbxl(1);
%       beats = detect_qrs(s);
%
%   See also FETCH_PTBXL, READ_WFDB, GENERATE_ECG.

if nargin < 2 || isempty(cfg), cfg = config(); end
if nargin < 3 || isempty(T),   T = ptbxl_metadata(cfg); end
if nargin < 4, leadOpt = ""; end

r = find(T.ecg_id == ecgId, 1);
if isempty(r)
    error('signal:ptbxlUnknownId', 'ecg_id %d is not in the PTB-XL metadata', ecgId);
end
rel  = T.("filename_" + cfg.ptbxl_records)(r);
base = fullfile(cfg.ptbxl_root, rel);
if ~isfile(base + ".hea")
    error('signal:ptbxlMissing', ...
        'Record %d not downloaded (%s). Run fetch_ptbxl(%d) first.', ecgId, base, ecgId);
end

rec = read_wfdb(base);
leadAuto = false;
leadTable = table();
if strlength(string(leadOpt)) > 0 && lower(string(leadOpt)) == "auto"
    pick = pick_lead(rec, cfg);
    lead = pick.index;
    leadAuto = true;
    leadTable = pick.table;
else
    lead = find(rec.names == cfg.ptbxl_lead, 1);
    if isempty(lead)
        error('signal:ptbxlLead', 'Record %d has no lead %s', ecgId, cfg.ptbxl_lead);
    end
end
x = rec.sig(:, lead);

% Bring the record to the pipeline rate (spec section 8.7: 250 Hz).
% RESAMPLE applies an anti-aliasing low-pass (Signal Processing Toolbox).
if rec.fs ~= cfg.fs
    [p, q] = rat(cfg.fs / rec.fs);
    x = resample(x, p, q);
end

t = (0:numel(x)-1)' / cfg.fs;
quality = repmat(signal_quality(x, cfg), numel(t), 1);
s = struct('t', t, 'ecg', x, 'quality', quality);

info = struct('ecg_id', ecgId, 'file', rel, 'fs_record', rec.fs, ...
              'lead', rec.names(lead), 'leadAuto', leadAuto, ...
              'leadTable', leadTable);
optional = ["patient_id" "age" "sex" "scp_codes" "strat_fold" ...
            "baseline_drift" "static_noise" "burst_noise" "electrodes_problems"];
for name = optional(ismember(optional, string(T.Properties.VariableNames)))
    info.(char(name)) = T.(char(name))(r);
end
end
