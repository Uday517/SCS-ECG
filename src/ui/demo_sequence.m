function ok = demo_sequence(mode)
%DEMO_SEQUENCE The demo script, rehearsed headless or shown on the monitor.
%   OK = DEMO_SEQUENCE()          run every scenario through the real engine,
%                                 print what the audience will see, check it
%   DEMO_SEQUENCE('live')         print the script and open the monitor
%   OK = DEMO_SEQUENCE('quiet')   no printing, used by TEST_DEMO
%
%   This is the answer to "is the demo ready?": it drives the same session
%   engine as ECG_MONITOR, so if the rehearsal passes, the screen behaves.
%
%   See also ECG_MONITOR, SESSION_STEP, TEST_DEMO.

if nargin < 1 || isempty(mode), mode = 'rehearse'; end
mode = lower(string(mode));

cfg  = config();
quiet = mode == "quiet";

% Each row: scenario, seconds on screen, expected cause ("" = no alarm),
% and one sentence for the presenter.
plan = {
    'normal',      10, '',             'Sinus rhythm 75 bpm - no alarm, green banner.'
    'bradycardia',  8, 'bradycardia',  '45 bpm - below the low limit, medium alarm + audible.'
    'tachycardia',  8, 'tachycardia',  '150 bpm - above the high limit, medium alarm.'
    'irregular',    8, '',             'Irregular RR - labelled, informational, no alarm.'
    'pvc',          8, '',             'Premature wide beats - labelled, informational.'
    'asystole',     8, 'asystole',     'Flat line - high alarm and electrode-off together (H10).'
    'lead_off',     8, 'lead_off',     'Electrode off - technical alarm, no rhythm conclusion.'
    'vf',           8, 'vf',           'Fibrillation - high alarm within 3 s.'
    'normal',       6, '',             'Back to sinus rhythm - the alarm clears after 3 s.'
    };

if ~quiet
    fprintf('\n%s\n', repmat('=', 1, 76));
    fprintf('SCS-ECG DEMO - what to press and what to say\n');
    fprintf('%s\n', repmat('=', 1, 76));
    fprintf('Start:  ecg_monitor        (role: Physician)\n');
    fprintf('Sound:  alarm_sound_check  (once, before the room fills)\n\n');
end

st  = session_init(cfg);
ok  = true;
res = cell(size(plan, 1), 5);

for i = 1:size(plan, 1)
    sc     = plan{i, 1};
    secs   = plan{i, 2};
    expect = string(plan{i, 3});

    st = session_scenario(st, sc);
    tFirst  = NaN;             % first alarm of any kind
    causeFirst = "";
    tExpect = NaN;             % first time the expected cause appears
    prio    = 0;
    cause   = "";
    audible = false;

    for k = 1:round(secs / cfg.tick_s)
        [st, f] = session_step(st, cfg);
        if isnan(tFirst) && f.active
            tFirst     = st.t;
            causeFirst = f.cause;
        end
        if expect ~= "" && isnan(tExpect) && f.cause == expect
            tExpect  = st.t;
            prio     = f.priority;
            audible  = f.audible;
        end
        cause = f.cause;
    end

    pass = (expect == "" && isnan(tFirst)) || (expect ~= "" && isfinite(tExpect));
    ok   = ok && pass;
    got  = cause;

    res(i, :) = {sc, tExpect, prio, got, pass};

    if ~quiet
        fprintf('[%s] %-12s %2d s  %s\n', tick(pass), upper(sc), secs, plan{i, 4});
        if expect == ""
            if isnan(tFirst)
                fprintf('        -> no alarm\n');
            else
                fprintf('        -> unexpected %s after %.1f s\n', upper(got), tFirst);
            end
        else
            fprintf('        -> %s, priority %d (%s), audible %d, after %.1f s', ...
                upper(expect), prio, prio_name(prio), audible, tExpect);
            if isfinite(tFirst) && tFirst < tExpect
                fprintf(' (first alarm was %s at %.1f s)', ...
                    upper(causeFirst), tFirst);
            end
            fprintf('\n');
        end
    end
end

if ~quiet
    fprintf('\n%s\n', repmat('-', 1, 76));
    fprintf('%-13s %8s %9s  %s\n', 'scenario', 'alarm at', 'priority', 'cause');
    for i = 1:size(res, 1)
        if isnan(res{i, 2})
            t = '-';
        else
            t = sprintf('%.1f s', res{i, 2});
        end
        fprintf('%-13s %8s %9s  %s\n', res{i, 1}, t, ...
            prio_name(res{i, 3}), res{i, 4});
    end
    fprintf('%s\n', repmat('-', 1, 76));
    if ok
        fprintf('REHEARSAL PASSED - every scenario behaved as specified.\n');
    else
        fprintf('REHEARSAL FAILED - do not demo until the rows above are fixed.\n');
    end
end

if mode == "live"
    if ~quiet, fprintf('\nOpening the monitor. Use the scenario buttons in this order.\n'); end
    ecg_monitor('Role', 'physician');
end
end

% ----------------------------------------------------------------------
function s = tick(pass)
if pass, s = 'PASS'; else, s = 'FAIL'; end
end

% ----------------------------------------------------------------------
function s = prio_name(p)
switch p
    case 1, s = 'HIGH';
    case 2, s = 'MEDIUM';
    case 3, s = 'LOW';
    otherwise, s = '-';
end
end
