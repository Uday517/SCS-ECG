function [st, frame] = session_step(st, cfg, wallNow)
%SESSION_STEP Advance the monitor by one tick and return a display frame.
%   [ST, FRAME] = SESSION_STEP(ST, CFG)
%   [ST, FRAME] = SESSION_STEP(ST, CFG, WALLNOW)   % real clock, for the GUI
%
%   One tick is one acquisition block, one analysis and one alarm
%   evaluation, in a fixed order: source, quality, beats, rhythm, watchdog,
%   alarms, log, audio, frame. Rendering happens afterwards in the UI and can
%   never delay the alarm decision (Design Specification section 10.4).
%
%   FRAME fields
%     t, ecg            visible window (frozen and scrolled when the user
%                       froze the display; alarms keep running regardless)
%     hr, label, quality, suppressed, pvc, vf
%     active, cause, text, priority, silenced, remaining, audible
%     alarms            every active alarm, highest priority first
%     audio             action for the caller: play / stop / none
%     advisory          classifier output, advisory only (SR-13)
%     log, selftest, frozen, scrollBack, t
%
%   See also SESSION_INIT, SESSION_ACK, SESSION_SILENCE, ECG_MONITOR.

if nargin < 2 || isempty(cfg),     cfg     = st.cfg;        end
if nargin < 3 || isempty(wallNow), wallNow = st.wallT + cfg.tick_s; end

fs = cfg.fs;
st.tickCount = st.tickCount + 1;
st.wallT     = wallNow;

% ---- acquisition: advance the playback cursor, looping the recording ----
idx  = zeros(1, 0);
acqOk = ~st.inject.acquireFail;

if acqOk
    last = numel(st.sig.t);
    idx  = st.pos : min(st.pos + st.n - 1, last);
    if isempty(idx) || st.pos > last
        % Loop the recording, but keep the clock monotonic: the asystole
        % timer, the silence timer and the event log may never run backwards.
        st.loopStart = st.t;
        st.pos       = 1;
        idx          = 1 : min(st.n, last);
    end
    if isempty(idx)
        acqOk = false;
    else
        st.pos       = idx(end) + 1;
        st.t         = st.loopStart + st.sig.t(idx(end));
        st.lastDataT = wallNow;            % fresh data arrived (SR-01)
    end
end

% ---- analysis on the trailing window ----------------------------------
seg = [];
if acqOk
    lo  = max(1, idx(end) - cfg.window_s*fs + 1);
    seg = struct('t',       st.loopStart + st.sig.t(lo:idx(end)), ...
                 'ecg',     st.sig.ecg(lo:idx(end)), ...
                 'quality', st.sig.quality(lo:idx(end)));

    % FR-11, SR-06: the alarm manager must see the *measured* quality, not
    % what the simulation believes it generated.
    [qlabel, st.qmetrics] = signal_quality(seg.ecg, cfg);
    seg.quality = repmat(qlabel, size(seg.ecg));

    st.beats = detect_qrs(seg, cfg);
    if st.beats.n > 0
        st.lastBeatT = st.beats.t_R(end);
    end
    st.rhythm  = rhythm_rules(st.beats, cfg, st.t, st.lastBeatT, seg);
    st.quality = qlabel;
    st.hr      = st.rhythm.hr;
    if qlabel == "LEAD_OFF"
        % A rate from a railed amplifier is not a measurement: the screen
        % shows no number rather than a plausible-looking one (SR-07).
        st.hr = NaN;
    end

    % FR-19: advisory only, once per second, never in the alarm path.
    if mod(st.tickCount, max(1, round(1 / cfg.tick_s))) == 0
        st.advisory = classify_ecg(seg, cfg);
    end
else
    % No data: draw no clinical conclusion from it (SR-01). The supervisor
    % raises the technical alarm; the rhythm state stays neutral so a stale
    % label cannot keep a physiological alarm alive.
    st.quality = "NO_SIGNAL";
    st.rhythm  = struct('label', "unknown", 'asystole', false, 'vf', false, ...
                        'hr', NaN, 'cv', NaN, 'pvc', false, 'irregular', ...
                        false, 'suppressed', true, 'quality', "POOR");
    st.hr      = NaN;
    st.advisory.class = "uncertain";
    st.advisory.od    = true;
end

% ---- watchdog and stale data (SR-01, SR-05) ----------------------------
[st.sup, faults] = supervisor_step(st.sup, wallNow, st.lastDataT, cfg);

% ---- deterministic alarm evaluation (SR-11) ----------------------------
[st.alarm, eSig] = alarm_update(st.alarm, st.rhythm, cfg, st.t);
[st.alarm, eSup] = alarm_fault(st.alarm, faults, cfg, st.t);
st.log = event_log_add(st.log, [eSig, eSup], st.role, session_context(st));

% ---- audible alarm decision (FR-09, FR-10) -----------------------------
[st.audio, audioAction] = alarm_audio_step(st.audio, st.alarm.audible, ...
    st.alarm.soundPriority, cfg, st.t);

% ---- display window ---------------------------------------------------
dispS = display_seconds(cfg);
if st.freeze && st.freezePos > 0
    endPos = st.freezePos - round(st.scrollBack * fs);
elseif acqOk
    endPos = idx(end);
else
    endPos = max(1, st.pos - 2);      % last frame we can still show
end
endPos = max(1, min(endPos, numel(st.sig.t)));
dlo    = max(1, endPos - dispS*fs + 1);

frame = struct();
frame.t          = st.sig.t(dlo:endPos);
frame.ecg        = st.sig.ecg(dlo:endPos);
frame.hr         = st.hr;
frame.label      = st.rhythm.label;
frame.quality    = st.quality;
frame.suppressed = st.rhythm.suppressed;
frame.pvc        = st.rhythm.pvc;
frame.vf         = st.rhythm.vf;
frame.active     = st.alarm.active;
frame.cause      = st.alarm.cause;
frame.text       = st.alarm.text;
frame.priority   = st.alarm.priority;
frame.alarms     = st.alarm.alarms;
frame.others     = st.alarm.others;
frame.audible    = st.alarm.audible;
frame.silenced   = st.alarm.active && ~st.alarm.audible;
frame.remaining  = max(0, st.alarm.silenced_until - st.t);
frame.audio      = audioAction;
frame.advisory   = st.advisory;
frame.log        = st.log;
frame.selftest   = st.selftest;
frame.frozen     = st.freeze;
frame.scrollBack = st.scrollBack;
frame.tNow       = st.t;
frame.nLog       = numel(st.log);
end
