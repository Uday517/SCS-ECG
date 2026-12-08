function n = test_lead_selection()
%TEST_LEAD_SELECTION The analysis lead is chosen from the recording, one
%   lead feeds display and alarms, and a clean record keeps lead II (FR-04,
%   SR-07).
cfg = config();
n = 0;

% ---- offline: nothing usable must not invent a lead ---------------------
rec = struct('fs', 360, 'names', ["I" "II" "III" "AVR" "AVL" "AVF" ...
        "V1" "V2" "V3" "V4" "V5" "V6"], 'sig', zeros(3600, 12));
p = pick_lead(rec, cfg);
assert(p.ok == false, 'a flat 12-lead record was accepted');
assert(p.name == "II", 'the fallback must be the default view (lead II)');
n = n + 2;

if ~isfile(fullfile(cfg.ptbxl_root, 'records500/00000/00002_hr.hea'))
    fprintf('  (no local PTB-XL cache: real-record lead checks skipped)\n');
    return;
end

% ---- a record with a clean lead II keeps it -----------------------------
[s, info] = load_ptbxl(2, cfg, [], 'auto');
b = detect_qrs(s, cfg);
assert(info.leadAuto && info.lead == "II", ...
    sprintf('record 2 chose %s instead of lead II', info.lead));
assert(abs(60/median(b.RR) - 46) < 6, 'record 2 rate changed with the lead');
n = n + 2;

% ---- low-voltage records must get a usable lead, not a blank rate -------
lowVolt = [1 103 2959 7310];
for id = lowVolt
    [s, info] = load_ptbxl(id, cfg, [], 'auto');
    b = detect_qrs(s, cfg);
    assert(info.leadAuto && strlength(string(info.lead)) > 0, ...
        sprintf('record %d has no analysis lead', id));
    assert(b.n >= 8, sprintf('record %d: %s still gives %d beats', ...
        id, info.lead, b.n));
    n = n + 2;
end

% ---- the demonstration set carries its lead -----------------------------
S = demo_signals(cfg);
for k = 1:numel(S)
    assert(strlength(string(S(k).lead)) >= 2, ...
        sprintf('%s has no analysis lead', S(k).key));
    n = n + 1;
end
end
