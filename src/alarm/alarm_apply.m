function [st, events] = alarm_apply(st, conds, scope, cfg, tNow)
%ALARM_APPLY Internal core of the alarm manager: raise, keep, expire.
%   [ST, EVENTS] = ALARM_APPLY(ST, CONDS, SCOPE, CFG, TNOW)
%
%   CONDS is a struct array with fields cause, text, priority, kind. Every
%   condition in CONDS is true now; every record of the same SCOPE whose
%   cause is absent from CONDS starts (or continues) its clear delay.
%
%   SCOPE keeps the owners apart: the rhythm/quality path owns "signal", the
%   supervisor owns "supervisor". One scope can never expire the alarms of
%   the other, which is what stops a quality event from suppressing an
%   asystole alarm (SR-06).
%
%   Events are structs: id, cause, text, priority, kind, t, role, source.
%   Kind is one of raised | reraised | cleared | acknowledged | silenced.
%
%   See also ALARM_UPDATE, ALARM_FAULT, ALARM_ACK, ALARM_SILENCE.

if nargin < 3 || isempty(scope), scope = "signal"; end
if nargin < 4 || isempty(cfg),   cfg   = config(); end
if nargin < 5 || isempty(tNow),  tNow  = 0;        end
if isempty(st), st = alarm_init(); end

events  = {};
if isempty(conds)
    conds = struct('cause', {}, 'text', {}, 'priority', {}, 'kind', {});
end
asked   = string({conds.cause});

% ---- keep the records that already exist -------------------------------
for k = 1:numel(st.alarms)
    a = st.alarms(k);

    % FR-10, SR-02: a silenced alarm re-raises itself when the timer expires.
    if a.state == "SILENCED" && tNow >= a.silencedUntil
        a.state         = "ACTIVE";
        a.silencedUntil = Inf;
        events{end+1}   = alarm_event(a, "reraised", tNow, ""); %#ok<AGROW>
    end

    % The absence timer belongs to the owner of the scope (SR-06).
    if a.scope == scope
        if any(asked == a.cause)
            a.tFalse = NaN;
        elseif isnan(a.tFalse)
            a.tFalse = tNow;
        end
    end
    st.alarms(k) = a;
end

% ---- raise what is new, refresh the text of what is not -----------------
for i = 1:numel(conds)
    c = conds(i);
    k = find(string({st.alarms.cause}) == c.cause, 1);
    if isempty(k)
        st.id = st.id + 1;
        rec = struct('id', st.id, 'cause', c.cause, 'text', c.text, ...
                     'kind', c.kind, 'priority', c.priority, ...
                     'state', "ACTIVE", 'tRaised', tNow, 'tFalse', NaN, ...
                     'silencedUntil', Inf, 'audible', true, 'scope', scope);
        st.alarms(end+1) = rec; %#ok<AGROW>
        events{end+1} = alarm_event(rec, "raised", tNow, ""); %#ok<AGROW>
    elseif st.alarms(k).text ~= c.text
        st.alarms(k).text = c.text;
    end
end

% ---- clear what has been false for long enough -------------------------
if ~isempty(st.alarms)
    keep = true(1, numel(st.alarms));
    for k = 1:numel(st.alarms)
        a = st.alarms(k);
        if a.scope == scope && ~isnan(a.tFalse) && ...
                (tNow - a.tFalse) >= cfg.clear_delay
            events{end+1} = alarm_event(a, "cleared", tNow, ""); %#ok<AGROW>
            keep(k) = false;
        end
    end
    st.alarms = st.alarms(keep);
end

st = alarm_refresh(st);
end

% ----------------------------------------------------------------------
function ev = alarm_event(a, kind, tNow, role)
ev = struct('id', a.id, 'cause', a.cause, 'text', a.text, ...
            'priority', a.priority, 'kind', string(kind), ...
            't', tNow, 'role', string(role), 'source', "AlarmManager");
end
