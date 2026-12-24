function n = test_demo_patients()
%TEST_DEMO_PATIENTS Every patient in the demonstration set behaves as the
%   runbook promises (FR-02, FR-06, UC-08 alt. 3a).
%   Needs the local PTB-XL cache; on a machine without it the test reports a
%   skip instead of failing, so `run_all_tests` still works after a clone.
cfg = config();
n = 0;

try
    S = demo_signals(cfg);
catch err
    fprintf('  skipped (no local PTB-XL cache: run demo_fetch)\n');
    fprintf('  %s\n', err.message);
    return;
end

for k = 1:numel(S)
    st = session_init(cfg, 'Generate', false);
    st = session_patient(st, S(k));
    st = session_record(st, S(k).s, "test:" + string(S(k).key));

    % Collect every cause seen in 8 s: asystole legitimately raises the
    % electrode-off alarm first (H10), and fibrillation a rate alarm first.
    seen = strings(1, 0);
    tExpect = NaN;
    prio = 0;
    for t = 1:round(8 / cfg.tick_s)
        [st, f] = session_step(st, cfg);
        if f.active
            seen(end+1) = f.cause;
            if f.cause == string(S(k).expects) && isnan(tExpect)
                tExpect = st.t;
                prio    = f.priority;
            end
        end
    end

    expect = string(S(k).expects);
    if expect == "none"
        assert(isempty(seen), sprintf('%s raised "%s", expected no alarm', ...
            S(k).key, strjoin(cellstr(unique(seen)), '", "')));
    else
        assert(any(seen == expect), sprintf('%s never raised "%s" (saw "%s")', ...
            S(k).key, expect, strjoin(cellstr(unique(seen)), ', ')));
        assert(tExpect <= 6, sprintf('%s: "%s" took %.1f s', ...
            S(k).key, expect, tExpect));
        assert(prio == 1 || prio == 2, sprintf('%s: wrong priority', S(k).key));
    end
    n = n + 1;

    % Every record must also be a usable signal, not a stretch of noise.
    assert(f.quality ~= "NO_SIGNAL", sprintf('%s: no signal', S(k).key));
    n = n + 1;
end

% The set must cover the alarms a demonstration needs and the two honest
% non-alarms (a rate below the limit, a label without an alarm).
assert(any(string({S.expects}) == "asystole"), 'no asystole patient');
assert(any(string({S.expects}) == "vf"), 'no VF patient');
assert(any(string({S.expects}) == "bradycardia"), 'no bradycardia patient');
assert(any(string({S.expects}) == "tachycardia"), 'no tachycardia patient');
n = n + 4;
end
