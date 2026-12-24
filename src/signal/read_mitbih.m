function rec = read_mitbih(base)
%READ_MITBIH Read a MIT-BIH Arrhythmia Database record (format 212, 2 leads).
%   REC = READ_MITBIH(BASE) where BASE is the path without extension, e.g.
%   "data/mitbih/100". Returns
%       rec.fs      sampling rate [Hz] (360 for MIT-BIH)
%       rec.names   signal names, e.g. ["MLII" "V5"]
%       rec.adc     samples as stored, nsamp x nlead (12-bit signed)
%       rec.mv      the same in millivolt, (adc - baseline)/gain
%       rec.lead    the lead a monitor should use (MLII when present)
%
%   Format 212 packs two 12-bit samples into three bytes, one sample per
%   signal per group. The reader is checked sample-for-sample against the
%   reference WFDB reader on real records.
%
%   See also READ_ATR, MITBIH_BEATS, MITBIH_FETCH.

hea = [base '.hea'];
fid = fopen(hea, 'r');
if fid < 0
    error('mitbih:noHeader', 'cannot open "%s"', hea);
end
first = fgetl(fid);
tok = split(string(strtrim(first)));
rec.name = tok(1);
nsig = str2double(tok(2));
rec.fs = str2double(tok(3));
rec.nsamp = str2double(tok(4));

rec.names = strings(1, nsig);
gain = zeros(1, nsig);
base0 = zeros(1, nsig);
fmt = strings(1, nsig);
for k = 1:nsig
    t = split(string(strtrim(fgetl(fid))));
    fmt(k)   = t(2);
    gain(k)  = str2double(t(3));
    base0(k) = str2double(t(5));      % ADC zero
    rec.names(k) = t(end);
end
fclose(fid);

if any(fmt ~= "212")
    error('mitbih:format', 'only format 212 is read here (got %s)', ...
        strjoin(cellstr(unique(fmt)), ','));
end
if nsig ~= 2
    error('mitbih:leads', 'MIT-BIH records here are 2-lead (got %d)', nsig);
end

fid = fopen([base '.dat'], 'r', 'ieee-le');
if fid < 0
    error('mitbih:noSignal', 'cannot open "%s"', [base '.dat']);
end
raw = fread(fid, inf, 'uint8=>double');
fclose(fid);

nGroup = floor(numel(raw) / 3);
if nGroup < 1
    error('mitbih:empty', 'empty signal file');
end
g = reshape(raw(1:3*nGroup), 3, nGroup)';

adc = zeros(nGroup, 2);
adc(:,1) = g(:,1) + bitand(g(:,2), 15) * 256;
adc(:,2) = g(:,3) + bitshift(bitand(g(:,2), 240), 4);

% 12-bit two's complement.
adc(adc >= 2048) = adc(adc >= 2048) - 4096;

rec.adc = adc;
rec.mv  = (adc - base0) ./ gain;
if any(rec.names == "MLII")
    rec.lead = find(rec.names == "MLII", 1);
else
    rec.lead = 1;
end
rec.gain = gain;
rec.baseline = base0;
end
