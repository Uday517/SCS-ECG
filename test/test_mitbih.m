function n = test_mitbih()
%TEST_MITBIH MIT-BIH readers, the AAMI matching rule, and (when the records
%   are on disk) a known score for record 100 (FR-05, NFR-07).
%   The parser is checked against a record written here byte by byte, so the
%   test needs no download; the real-record checks are skipped when
%   data/mitbih is empty.
cfg = config();
n = 0;

% ---- format 212 and annotation files, written and read back ------------
root = string(tempname);
mkdir(root);
cleaner = onCleanup(@() rmdir(root, 's')); %#ok<NASGU>
base = char(fullfile(root, "900"));

adc = [0 10; 100 -100; -1 2047; -2048 512; 7 7];      % 5 groups of 2 leads
write_212([base '.dat'], adc);
fid = fopen([base '.hea'], 'w');
fprintf(fid, '900 2 360 %d\n', size(adc,1));
fprintf(fid, '900.dat 212 200 11 1024 0 0 0 MLII\n');
fprintf(fid, '900.dat 212 200 11 1024 0 0 0 V5\n');
fclose(fid);

rec = read_mitbih(base);
assert(isequal(rec.adc, adc), 'format 212 not decoded');
assert(rec.fs == 360 && rec.lead == 1, 'header not read');
n = n + 2;

% annotations: (sample, code) pairs, deltas as the format stores them
ann = [77 1; 370 1; 662 5; 7000 28; 7001 1];
write_atr([base '.atr'], ann);
a = read_atr([base '.atr']);
assert(isequal(a.sample, ann(:,1)), 'annotation times not decoded');
assert(isequal(a.code, ann(:,2)), 'annotation codes not decoded');
n = n + 2;

[ref, kinds] = mitbih_beats(a);
assert(isequal(ref, [77; 370; 662; 7001]), 'beat selection kept a rhythm mark');
assert(kinds(3) == "V", 'beat class not mapped');
n = n + 2;

% ---- AAMI matching rule -------------------------------------------------
m = score_beats([100 200 300], [100 200 300], 10);
assert(m.tp == 3 && m.fp == 0 && m.fn == 0 && m.se == 1 && m.ppv == 1, ...
    'perfect match scored wrong');
m = score_beats([100 300], [100 200 300], 10);      % one missed
assert(m.tp == 2 && m.fn == 1 && abs(m.se - 2/3) < 1e-12, 'miss not counted');
m = score_beats([100 200 260], [100 200 300], 10);  % one early, one extra
assert(m.tp == 2 && m.fp == 1 && m.fn == 1, 'false positive not counted');
m = score_beats([100 105], [100 200], 10);          % double detection
assert(m.tp == 1 && m.fp == 1, 'double detection must cost a false positive');
n = n + 4;

% ---- real record, when it is on disk -----------------------------------
base100 = fullfile(cfg.mitbih_root, '100');
if ~isfile([base100 '.hea'])
    fprintf('  (no MIT-BIH data: run mitbih_fetch; real-record checks skipped)\n');
    return;
end

rec = read_mitbih(base100);
a   = read_atr([base100 '.atr']);
ref = mitbih_beats(a);
assert(numel(ref) == 2273, sprintf('record 100 has %d beats, read %d', 2273, numel(ref)));
assert(ref(1) == 77, 'first beat of record 100 is at sample 77');
n = n + 2;

% first minute: same preprocessing and matching as MITBIH_VALIDATE
y   = resample(rec.mv(:, rec.lead), cfg.fs, rec.fs);
n1  = round(60 * cfg.fs);
sig = struct('t', (0:n1-1)'/cfg.fs, 'ecg', y(1:n1), ...
             'quality', repmat("GOOD", n1, 1));
b   = detect_qrs(sig, cfg);
refBeat = ref(ref * cfg.fs / rec.fs < n1) * cfg.fs / rec.fs;
m   = score_beats(round(b.t_R * cfg.fs), round(refBeat), ...
                  round(cfg.mitbih_match_s * cfg.fs));
assert(m.se > 0.98 && m.ppv > 0.98, ...
    sprintf('record 100 first 60 s: Se %.3f PPV %.3f', m.se, m.ppv));
n = n + 1;
end

% ----------------------------------------------------------------------
function write_212(file, adc)
fid = fopen(char(file), 'w', 'ieee-le');
for k = 1:size(adc,1)
    s1 = adc(k,1); s2 = adc(k,2);
    if s1 < 0, s1 = s1 + 4096; end
    if s2 < 0, s2 = s2 + 4096; end
    b0 = bitand(s1, 255);
    b1 = bitor(bitshift(bitand(s1, 3840), -8), bitshift(bitand(s2, 3840), -4));
    b2 = bitand(s2, 255);
    fwrite(fid, [b0 b1 b2], 'uint8');
end
fclose(fid);
end

% ----------------------------------------------------------------------
function write_atr(file, ann)
% WFDB annotation stream: 6-bit code in the high byte, 10-bit gap in the
% low bits. Gaps above 1023 samples use the skip field (code 59).
fid = fopen(char(file), 'w', 'ieee-le');
prev = 0;
for k = 1:size(ann,1)
    d = ann(k,1) - prev;
    prev = ann(k,1);
    while d > 1023
        v = d;                            % one skip carries the whole gap
        b = [bitand(v,255), bitand(bitshift(v,-8),255), ...
             bitand(bitshift(v,-16),255), bitand(bitshift(v,-24),255)];
        fwrite(fid, [0 59*4], 'uint8');
        fwrite(fid, [b(3) b(4)], 'uint8');
        fwrite(fid, [b(1) b(2)], 'uint8');
        d = 0;
    end
    fwrite(fid, [mod(d,256) ann(k,2)*4 + floor(d/256)], 'uint8');
end
fwrite(fid, [0 0], 'uint8');
fclose(fid);
end
