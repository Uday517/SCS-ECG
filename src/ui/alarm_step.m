function [S, out] = alarm_step(S, t, data_ok, rhythm, hr, lead_off, L)
%ALARM_STEP  Deterministic alarm decision (safety function SF-01).
%   Inputs : time t [s], data_ok (fresh data arrived), rhythm label,
%            heart rate, lead_off flag, limits L.
%   Output : out.priority ('NONE','LOW','MEDIUM','HIGH'), out.text,
%            out.audible (false while silenced, re-raised afterwards).
%   NOTE: there is deliberately NO machine-learning input (SR-13).
    if data_ok, S.last_data_t = t; end
    stale = isnan(S.last_data_t) || (t - S.last_data_t) > L.stale_s;

    pri = 0; txt = 'OK';
    if stale
        pri = 3; txt = 'NO SIGNAL';              % never show stale as live
    else
        if any(strcmp(rhythm, {'ASYSTOLE','VF'}))
            pri = 3; txt = ['LIFE-THREATENING: ' rhythm];
        end
        if ~isnan(hr) && (hr > L.hr_high || hr < L.hr_low) && pri < 2
            pri = 2; txt = sprintf('HR OUT OF LIMITS: %.0f', hr);
        end
        if lead_off && pri < 1
            pri = 1; txt = 'TECHNICAL: ELECTRODE OFF';
        elseif lead_off
            txt = [txt ' (+ electrode off)'];     % never masks a higher alarm
        end
    end
    names = {'NONE','LOW','MEDIUM','HIGH'};
    out.priority = names{pri+1};
    out.text     = txt;
    out.audible  = pri > 0 && t >= S.silenced_until;
    if pri > 0 && isfinite(S.silenced_until) && t >= S.silenced_until
        S.log{end+1} = sprintf('t=%.1f silence expired, alarm re-raised', t);
        S.silenced_until = -inf;
    end
end
