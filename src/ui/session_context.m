function ctx = session_context(st)
%SESSION_CONTEXT What an event record needs beside the event itself (FR-14).
%   CTX = SESSION_CONTEXT(ST) returns patient, record, hr and rhythm at this
%   moment. The screen shows a short table; the CSV export carries all of it,
%   which is the "extra detail" a nurse or physician needs when the log is
%   handed to someone else.
%
%   See also EVENT_LOG_ADD, SESSION_PATIENT.

ctx = struct('patient', st.patient.key, 'record', st.patient.ecg_id, ...
             'hr', st.hr, 'rhythm', st.rhythm.label);
end
