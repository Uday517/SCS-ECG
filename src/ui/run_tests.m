function run_tests()
%RUN_TESTS  Runs every test and prints PASS/FAIL. Type:  run_tests
    global NFAIL; NFAIL = 0;
    L = default_limits();

    % ---- safety calculations vs. numbers in the document ----------------
    R = safety_calcs(false);
    check('PFD monthly = 1.82e-4',      abs(R.pfd_monthly-1.82e-4) < 1e-6);
    check('PFD yearly  = 2.19e-3',      abs(R.pfd_yearly-2.19e-3)  < 1e-5);
    check('LOPA RRF = 500',             abs(R.RRF-500) < 1e-9);
    check('LOPA target PFD = 2e-3',     abs(R.target_pfd-2e-3) < 1e-12);
    check('FTA sum = 1.4e-3',           abs(R.fta_sum-1.4e-3) < 1e-9);
    check('FTA meets target 2e-3',      R.fta_exact < R.target_pfd);
    check('FTA B5=1e-3 misses target',  R.fta_B5 > R.target_pfd);
    check('FTA B3=1e-3 misses target',  R.fta_B3 > R.target_pfd);
    check('Function points: UFP 144, AFP 137', R.ufp==144 && R.afp==137);
    check('COCOMO PM approx 17.3',      abs(R.cocomo.PM-17.3) < 0.2);
    check('ETA 0.854',                  abs(R.eta_ok-0.854) < 0.001);

    % ---- signal chain ---------------------------------------------------
    [e, fs] = ecg_generate('nsr', 30, 1);
    r = classify_rhythm(e(end-10*fs+1:end), fs);
    check('NSR classified NORMAL',      strcmp(r.label,'NORMAL'));
    check('NSR heart rate 75 +/- 3',    abs(r.hr-75) < 3);
    [e, fs] = ecg_generate('tachy', 30, 1);
    r = classify_rhythm(e(end-10*fs+1:end), fs);
    check('Tachy classified TACHY',     strcmp(r.label,'TACHY'));
    [e, fs] = ecg_generate('brady', 30, 1);
    r = classify_rhythm(e(end-10*fs+1:end), fs);
    check('Brady classified BRADY',     strcmp(r.label,'BRADY'));
    [e, fs] = ecg_generate('asystole', 30, 1);
    r = classify_rhythm(e(end-10*fs+1:end), fs);
    check('Asystole classified',        strcmp(r.label,'ASYSTOLE'));
    r = classify_rhythm(e(end-10*fs+1:end), fs, true);   % H10: lead off
    check('Asystole NOT masked by lead-off', strcmp(r.label,'ASYSTOLE'));
    [e, fs] = ecg_generate('vf', 30, 1);
    r = classify_rhythm(e(end-10*fs+1:end), fs);
    check('VF classified',              strcmp(r.label,'VF'));
    check('heart_rate empty -> NaN',    isnan(heart_rate([], 10)));
    qrs = detect_qrs(ecg_generate('nsr',10,2), 250);
    check('No double counting (RR>0.2s)', all(diff(qrs) > 0.2));

    % ---- alarm manager --------------------------------------------------
    S = alarm_init();
    [S, o] = alarm_step(S, 10, true, 'ASYSTOLE', NaN, false, L);
    check('Asystole -> HIGH + audible', strcmp(o.priority,'HIGH') && o.audible);
    S = alarm_silence(S, 10, L);
    [S, o] = alarm_step(S, 11, true, 'ASYSTOLE', NaN, false, L);
    check('Silenced: HIGH but not audible', strcmp(o.priority,'HIGH') && ~o.audible);
    [S, o] = alarm_step(S, 10+L.silence_s+1, true, 'ASYSTOLE', NaN, false, L);
    check('Silence re-raised after 120 s', o.audible);
    S = alarm_init();
    [~, o] = alarm_step(S, 5, true, 'ASYSTOLE', NaN, true, L);
    check('Lead-off does not mask HIGH', strcmp(o.priority,'HIGH'));
    [~, o] = alarm_step(S, 5, true, 'NORMAL', 75, true, L);
    check('Lead-off alone -> LOW technical', strcmp(o.priority,'LOW'));
    [S, ~] = alarm_step(S, 5, true, 'NORMAL', 75, false, L);
    [~, o] = alarm_step(S, 5+L.stale_s+1, false, 'NORMAL', 75, false, L);
    check('Stale data -> NO SIGNAL', strcmp(o.text,'NO SIGNAL'));
    [~, o] = alarm_step(alarm_init(), 5, true, 'NORMAL', 150, false, L);
    check('HR 150 -> MEDIUM',           strcmp(o.priority,'MEDIUM'));
    [~, o] = alarm_step(alarm_init(), 5, true, 'NORMAL', 75, false, L);
    check('Normal -> no alarm',         strcmp(o.priority,'NONE') && ~o.audible);

    % ---- limit changes (H5) --------------------------------------------
    [~, ok] = apply_limit_change(L, 'hr_high', 130, 'patient');
    check('Patient may not change limits', ~ok);
    [~, ok] = apply_limit_change(L, 'hr_high', 130, 'clinician');
    check('Clinician valid change accepted', ok);
    [L2, ok] = apply_limit_change(L, 'hr_high', 500, 'clinician');
    check('Out-of-bounds rejected, old value kept', ~ok && L2.hr_high == L.hr_high);
    [~, ok] = apply_limit_change(L, 'hr_high', NaN, 'admin');
    check('NaN rejected',               ~ok);

    % ---- end-to-end: asystole must alarm within 4 s of the last beat -----
    [ecg, fs] = ecg_generate('nsr_then_asystole', 40, 1);
    S = alarm_init(); t_alarm = NaN;
    for t = 1:40
        seg = ecg(max(1,(t-10)*fs+1):t*fs);
        r = classify_rhythm(seg, fs);
        [S, o] = alarm_step(S, t, true, r.label, r.hr, false, L);
        if isnan(t_alarm) && strcmp(o.priority,'HIGH'), t_alarm = t; end
    end
    check('Asystole at 20 s alarmed by 27 s', t_alarm <= 27 && t_alarm >= 20);

    if NFAIL == 0, fprintf('\nALL TESTS PASSED\n'); else, error('%d test(s) FAILED', NFAIL); end
end

function check(name, cond)
    global NFAIL;
    if cond, fprintf('PASS  %s\n', name);
    else,    fprintf('FAIL  %s\n', name); NFAIL = NFAIL + 1; end
end
