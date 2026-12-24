function [st, events] = alarm_update(st, rhythm, cfg, tNow)
%ALARM_UPDATE One evaluation of the physiological and quality alarms.
%   [ST, EVENTS] = ALARM_UPDATE(ST, RHYTHM, CFG, TNOW)
%
%   RHYTHM is the deterministic rhythm state produced by RHYTHM_RULES:
%   label, asystole, vf, hr, quality.
%
%   Raised conditions and priorities (Design Specification section 9.2):
%     asystole, VF         highest priority, never disabled (SR-02)
%     tachycardia/brady	medium priority, only on a usable signal (FR-07, FR-11)
%     electrode off        technical, after LEAD_OFF for cfg.lead_off_timeout
%                          (UC-07); it never masks the asystole alarm (SR-06)
%
%   The clear delay, the acknowledge/silence state and the event list live in
%   ALARM_APPLY; this function only decides what is true now.
%
%   See also ALARM_APPLY, ALARM_ACK, ALARM_SILENCE, ALARM_FAULT.

if nargin < 3 || isempty(cfg),  cfg  = config(); end
if nargin < 4 || isempty(tNow), tNow = 0;        end
if isempty(st), st = alarm_init(); end

quality = string(rhythm.quality);
hr      = rhythm.hr;
usable  = quality == "GOOD";          % FR-11: no rate alarm on an unusable signal
if isfield(rhythm, 'cv') && isfinite(rhythm.cv) && rhythm.cv > cfg.vf_rr_cv
    usable = false;                   % a rate from a chaotic trace is no rate
end

conds = struct('cause', {}, 'text', {}, 'priority', {}, 'kind', {});

% SR-02: asystole and VF are the highest priority and are raised on any
% signal quality, because an absent QRS is an alarm, not a quality event (H10).
if rhythm.asystole
    conds(end+1) = condition("asystole", "ASYSTOLE", ...
        cfg.prio_asystole, "physiological");
end
if rhythm.vf
    conds(end+1) = condition("vf", "VENTRICULAR FIBRILLATION", ...
        cfg.prio_vf, "physiological");
end

% FR-07: rate limits, but only when the rate itself is trustworthy.
if usable && ~rhythm.asystole && ~rhythm.vf && isfinite(hr)
    if hr > cfg.hr_high
        conds(end+1) = condition("tachycardia", ...
            sprintf("TACHYCARDIA %d bpm", round(hr)), cfg.prio_hr, ...
            "physiological");
    elseif hr < cfg.hr_low
        conds(end+1) = condition("bradycardia", ...
            sprintf("BRADYCARDIA %d bpm", round(hr)), cfg.prio_hr, ...
            "physiological");
    end
end

% UC-07, SR-01: electrode off is a technical alarm, but only after it has
% lasted cfg.lead_off_timeout, so a single dropped sample does not alarm.
if quality == "LEAD_OFF"
    if isnan(st.leadOffSince)
        st.leadOffSince = tNow;
    end
    if (tNow - st.leadOffSince) >= cfg.lead_off_timeout
        conds(end+1) = condition("lead_off", "ELECTRODE OFF", ...
            cfg.prio_lead_off, "technical");
    end
else
    st.leadOffSince = NaN;
end

[st, events] = alarm_apply(st, conds, "signal", cfg, tNow);
end

% ----------------------------------------------------------------------
function c = condition(cause, text, priority, kind)
c = struct('cause', string(cause), 'text', string(text), ...
           'priority', priority, 'kind', string(kind));
end
