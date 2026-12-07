function n = test_rhythms()
%TEST_RHYTHMS FR-01/FR-06: every generated rhythm reaches the right label
%   through the real quality and detection chain (no oracle labels).
cfg = config();
rng(0);
n = 0;

cases = {'normal', 'normal'; 'bradycardia', 'bradycardia'; ...
         'tachycardia', 'tachycardia'; 'irregular', 'irregular'; ...
         'pvc', 'pvc'; 'vf', 'vf'; 'asystole', 'asystole'};

for k = 1:size(cases, 1)
    [s, ~] = generate_ecg(10, 75, cases{k, 1}, cfg);
    s.quality = repmat(signal_quality(s.ecg, cfg), numel(s.t), 1);
    beats  = detect_qrs(s, cfg);
    rhythm = rhythm_rules(beats, cfg, s.t(end), NaN, s);
    assert(rhythm.label == cases{k, 2}, ...
        sprintf('%s was labelled %s', cases{k, 1}, rhythm.label));
    n = n + 1;
end

% H10, SR-06: a flat trace is ambiguous between asystole and electrode-off.
% The quality layer calls it LEAD_OFF, and the asystole rule must still run -
% an absent QRS is an alarm, not a quality event.
[s, ~] = generate_ecg(10, 75, "asystole", cfg);
beats  = detect_qrs(s, cfg);
q      = signal_quality(s.ecg, cfg);
rhythm = rhythm_rules(beats, cfg, 10, NaN, s);
assert(q == "LEAD_OFF", 'a flat trace must be flagged as LEAD_OFF');
assert(rhythm.asystole, 'lead-off suppressed the asystole rule (SR-06)');
n = n + 2;
end
