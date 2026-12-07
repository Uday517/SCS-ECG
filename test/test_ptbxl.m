function n = test_ptbxl()
%TEST_PTBXL WFDB reading and PTB-XL loading, offline (FR-02, UC-08 alt. 3a).
%   Writes a small PTB-XL-shaped record (header, format-16 signal file and
%   metadata CSV) to a temporary folder, so the test needs no download and
%   is deterministic.
cfg = config();
rng(0);
root = string(tempname);
mkdir(root);
cleaner = onCleanup(@() rmdir(root, 's'));

% Lead II: a synthetic 75 bpm ECG generated at 500 Hz and stored the way
% PTB-XL stores it (int16, 1000 units per mV, baseline 0). Lead I uses
% gain 200 and baseline 10 to exercise (adc - baseline) / gain.
cfg500 = cfg;
cfg500.fs = 500;
[g, truth] = generate_ecg(10, 75, "normal", cfg500);
adcII = round(g.ecg * 1000);
adcI  = 10 + round(0.3 * sin(2*pi*g.t) * 200);

rel = "records500/00000/00007_hr";
write_record(fullfile(root, rel), {adcI, adcII}, ["I" "II"], [200 1000], [10 0], 500, "16", 0);

% ---- read_wfdb ---------------------------------------------------------
rec = read_wfdb(fullfile(root, rel));
assert(rec.fs == 500 && isequal(rec.names, ["I" "II"]), 'header not read');
n = 1;
assert(max(abs(rec.sig(:,2) - adcII/1000)) < 1e-12, 'lead II not scaled to mV');
n = n + 1;
assert(max(abs(rec.sig(:,1) - (adcI - 10)/200)) < 1e-12, 'baseline/gain not applied');
n = n + 1;

bad = fullfile(root, "bad/00009_hr");
write_record(bad, {adcI, adcII}, ["I" "II"], [200 1000], [10 0], 500, "16", 1);
assert(throws_id(@() read_wfdb(bad), 'signal:wfdbChecksum'), ...
    'wrong checksum accepted (SR-01)');
n = n + 1;

fmt = fullfile(root, "fmt/00010_hr");
write_record(fmt, {adcI, adcII}, ["I" "II"], [200 1000], [10 0], 500, "212", 0);
assert(throws_id(@() read_wfdb(fmt), 'signal:wfdbFormat'), ...
    'unsupported format was read');
n = n + 1;

% ---- load_ptbxl ----------------------------------------------------------
fid = fopen(fullfile(root, "ptbxl_database.csv"), 'w');
fprintf(fid, 'ecg_id,patient_id,scp_codes,strat_fold,filename_lr,filename_hr\n');
fprintf(fid, '7,123.0,"{''NORM'': 100.0, ''SR'': 0.0}",3,records100/00000/00007_lr,%s\n', rel);
fprintf(fid, '8,124.0,"{''NORM'': 100.0}",5,records100/00000/00008_lr,records500/00000/00008_hr\n');
fclose(fid);

cfgT = cfg;
cfgT.ptbxl_root = root;
[s, info] = load_ptbxl(7, cfgT);
assert(numel(s.t) == 10*cfg.fs && s.t(1) == 0 && isequal(size(s.ecg), size(s.t)), ...
    'record not resampled to cfg.fs');
n = n + 1;
assert(all(s.quality == "GOOD"), 'clean record not labelled GOOD');
n = n + 1;
assert(info.ecg_id == 7 && info.strat_fold == 3 && info.fs_record == 500 ...
    && info.lead == "II", 'metadata not returned');
n = n + 1;

beats = detect_qrs(s, cfg);
assert(abs(beats.n - numel(truth.t_R)) <= 1, ...
    sprintf('beat count %d vs truth %d on the loaded record', beats.n, numel(truth.t_R)));
n = n + 1;
assert(abs(median(beats.HR) - 75) < 5, ...
    sprintf('HR %.1f bpm on the loaded record', median(beats.HR)));
n = n + 1;

assert(throws_id(@() load_ptbxl(99, cfgT), 'signal:ptbxlUnknownId'), ...
    'unknown ecg_id accepted');
n = n + 1;
assert(throws_id(@() load_ptbxl(8, cfgT), 'signal:ptbxlMissing'), ...
    'missing record file not reported');
n = n + 1;

% ---- patient_review: what the patient browser shows ---------------------
fid = fopen(fullfile(root, "scp_statements.csv"), 'w');
fprintf(fid, ',description,diagnostic,form,rhythm,diagnostic_class\n');
fprintf(fid, 'NORM,normal ECG,1.0,,,NORM\n');
fprintf(fid, 'SR,sinus rhythm,,,1.0,\n');
fclose(fid);
r = patient_review(7, cfgT);
assert(isequal(r.findings.code, ["NORM"; "SR"]) && r.findings.likelihood(1) == 100 ...
    && r.findings.description(1) == "normal ECG" ...
    && r.findings.diagnostic_class(1) == "NORM" && r.findings.diagnostic_class(2) == "", ...
    'cardiologist labels not parsed');
n = n + 1;
assert(r.rhythm.label == "normal" && r.beats.n == beats.n, ...
    'review analysis differs from the pipeline');
n = n + 1;
assert(~r.lowVoltage && r.voltage > cfg.low_voltage_mv, ...
    'a full-amplitude record was flagged as low voltage');
n = n + 1;

% ---- session playback --------------------------------------------------
st = session_init(cfg);
st = session_record(st, s, "ptbxl:7");
assert(numel(st.sig.t) >= st.duration*cfg.fs ...
    && isequal(st.sig.ecg(1:numel(s.ecg)), s.ecg) ...
    && max(abs(diff(st.sig.t) - 1/cfg.fs)) < 1e-9, 'record not tiled for playback');
n = n + 1;
f = [];
for k = 1:200, [st, f] = session_step(st, cfg); end
assert(abs(f.hr - 75) < 10, sprintf('HR %.1f bpm while playing the record', f.hr));
n = n + 1;
end

% ----------------------------------------------------------------------
function write_record(base, adc, names, gains, baselines, fs, fmt, checkOffset)
% Write a WFDB record: header plus interleaved little-endian int16 samples.
folder = fileparts(base);
if ~isfolder(folder), mkdir(folder); end
[~, name] = fileparts(base);
M = [adc{:}]';                                    % nsig x N
fid = fopen(base + ".dat", 'w', 'ieee-le');
fwrite(fid, M, 'int16');                          % column order = interleaved
fclose(fid);
fid = fopen(base + ".hea", 'w');
fprintf(fid, '%s %d %d %d\n', name, size(M,1), fs, size(M,2));
for k = 1:size(M,1)
    cs = mod(sum(M(k,:)) + checkOffset, 2^16);
    fprintf(fid, '%s.dat %s %.1f(%d)/mV 16 0 %d %d 0 %s\n', ...
        name, fmt, gains(k), baselines(k), M(k,1), cs, names(k));
end
fclose(fid);
end

function tf = throws_id(fn, id)
try
    fn();
    tf = false;
catch err
    tf = strcmp(err.identifier, id);
end
end
