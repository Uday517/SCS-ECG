function [st, frame] = session_step(st, cfg)
%SESSION_STEP Advance the monitor by one tick and return a display frame.
%   [ST, FRAME] = SESSION_STEP(ST, CFG)
%
%   FRAME fields (everything the UI needs, nothing it has to compute):
%       t, ecg      visible window (last display_s seconds)
%       hr          heart rate [bpm] or NaN
%       label       rhythm label
%       quality     GOOD | POOR | LEAD_OFF
%       active, cause, priority, silenced   alarm state

if nargin < 2 || isempty(cfg), cfg = st.cfg; end

% ---- advance the cursor, looping the recording -----------------------
last = numel(st.sig.t);
idx  = st.pos : min(st.pos + st.n - 1, last);
if isempty(idx) || st.pos > last
    st.pos = 1;
    idx    = 1 : min(st.n, last);
end
st.pos = idx(end) + 1;
st.t   = st.sig.t(idx(end));

% ---- analysis on the last window -------------------------------------
lo  = max(1, idx(end) - st.window_s*cfg.fs + 1);
seg = struct('t',       st.sig.t(lo:idx(end)), ...
             'ecg',     st.sig.ecg(lo:idx(end)), ...
             'quality', st.sig.quality(lo:idx(end)));

beats       = detect_qrs(seg, cfg);
st.rhythm   = rhythm_rules(beats, cfg, st.t);
st.alarm    = alarm_update(st.alarm, st.rhythm, cfg, st.t);
st.hr       = st.rhythm.hr;
[qlabel, ~] = signal_quality(seg.ecg, cfg);

% ---- display window ---------------------------------------------------
dlo   = max(1, idx(end) - st.display_s*cfg.fs + 1);
frame = struct();
frame.t        = st.sig.t(dlo:idx(end));
frame.ecg      = st.sig.ecg(dlo:idx(end));
frame.hr       = st.hr;
frame.label    = st.rhythm.label;
frame.quality  = qlabel;
frame.active   = st.alarm.active;
frame.cause    = st.alarm.cause;
frame.priority = st.alarm.priority;
frame.silenced = st.alarm.silenced_until > st.t;
frame.remaining = max(0, st.alarm.silenced_until - st.t);
end
