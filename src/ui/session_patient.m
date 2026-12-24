function st = session_patient(st, entry)
%SESSION_PATIENT Remember which patient the monitor is showing (FR-14, UC-09).
%   ST = SESSION_PATIENT(ST, ENTRY) with ENTRY a row of DEMO_SIGNALS
%   (key, label, dataset, source, ecg_id). Every event written afterwards
%   carries it, and the screen can show what the dataset says beside what the
%   chain says.
%
%   The dataset label is descriptive only: it never reaches the alarm path
%   (SR-11, SR-13).
%
%   See also SESSION_RECORD, DEMO_SIGNALS.

lead = "II";
if isfield(entry, 'lead') && strlength(string(entry.lead)) > 0
    lead = upper(string(entry.lead));
end
st.patient = struct('key', string(entry.key), 'label', string(entry.label), ...
                    'dataset', string(entry.dataset), ...
                    'source', string(entry.source), ...
                    'ecg_id', entry.ecg_id, 'lead', lead);
end
