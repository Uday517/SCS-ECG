function rec = read_wfdb(base)
%READ_WFDB Read a WFDB record in format 16 (as used by PTB-XL), base MATLAB only.
%   REC = READ_WFDB(BASE) reads BASE.hea and the signal file it names.
%       rec.name   record name from the header
%       rec.fs     sampling frequency [Hz]
%       rec.names  1 x nsig string, signal descriptions (lead names, e.g. "II")
%       rec.sig    N x nsig physical values [mV]
%
%   Physical value = (adc - baseline) / gain, as the WFDB header defines it.
%   Only format 16 (little-endian int16, interleaved) in mV is supported.
%   Anything else, a length mismatch or a wrong checksum is rejected rather
%   than misread: corrupt data must never reach the display as a live
%   signal (SR-01, SR-12).
%
%   See also LOAD_PTBXL.

hea = string(base) + ".hea";
if ~isfile(hea)
    error('signal:wfdbMissing', 'WFDB header not found: %s', hea);
end

lines = strtrim(splitlines(string(fileread(hea))));
lines = lines(lines ~= "" & ~startsWith(lines, "#"));
if isempty(lines)
    error('signal:wfdbHeader', 'Empty WFDB header: %s', hea);
end

% Record line: name nsig fs[/counter] [nsamp ...]. Multi-segment records
% ("name/segments") are not supported.
head = split(lines(1));
if numel(head) < 3 || contains(head(1), "/")
    error('signal:wfdbHeader', 'Unsupported record line in %s', hea);
end
nsig  = str2double(head(2));
fs    = str2double(regexp(head(3), '^[0-9.eE+-]+', 'match', 'once'));
nsamp = NaN;
if numel(head) >= 4, nsamp = str2double(head(4)); end
if ~(nsig >= 1) || ~(fs > 0) || numel(lines) < 1 + nsig
    error('signal:wfdbHeader', 'Malformed record line in %s', hea);
end

% Signal lines: file format gain(baseline)/units adcres adczero initval
%               checksum blocksize description
file     = strings(1, nsig);
names    = strings(1, nsig);
gain     = zeros(1, nsig);
baseline = zeros(1, nsig);
initval  = NaN(1, nsig);
checksum = NaN(1, nsig);
for k = 1:nsig
    tok = split(lines(1 + k));
    if numel(tok) < 3
        error('signal:wfdbHeader', 'Signal line %d too short in %s', k, hea);
    end
    if tok(2) ~= "16"
        error('signal:wfdbFormat', ...
            'Signal %d uses WFDB format %s; only format 16 is supported', k, tok(2));
    end
    adczero = 0;
    if numel(tok) >= 5, adczero = str2double(tok(5)); end
    if numel(tok) >= 6, initval(k)  = str2double(tok(6)); end
    if numel(tok) >= 7, checksum(k) = str2double(tok(7)); end
    if numel(tok) >= 9, names(k)    = join(tok(9:end), " "); end

    [gain(k), baseline(k), units] = parse_gain(tok(3), adczero);
    if units ~= "mV"
        error('signal:wfdbUnits', 'Signal %d is in %s; only mV is supported', k, units);
    end
    file(k) = tok(1);
end
if numel(unique(file)) ~= 1
    error('signal:wfdbFormat', 'Signals spread over several files are not supported');
end

% Samples are interleaved: s1[1] s2[1] ... sN[1] s1[2] ...
dat = fullfile(fileparts(hea), file(1));
fid = fopen(dat, 'r', 'ieee-le');
if fid < 0
    error('signal:wfdbMissing', 'WFDB signal file not found: %s', dat);
end
closer = onCleanup(@() fclose(fid));
v = fread(fid, Inf, 'int16=>double');
if isempty(v) || mod(numel(v), nsig) ~= 0
    error('signal:wfdbLength', 'Signal file %s does not hold whole frames', dat);
end
adc = reshape(v, nsig, []);
if ~isnan(nsamp) && nsamp > 0 && size(adc, 2) ~= nsamp
    error('signal:wfdbLength', '%s holds %d samples, header says %d', ...
        dat, size(adc, 2), nsamp);
end

% Integrity: the header's checksum is the 16-bit sum of each signal's
% samples, and initval is its first sample (catches truncated downloads).
for k = 1:nsig
    if ~isnan(checksum(k)) && mod(sum(adc(k, :)) - checksum(k), 2^16) ~= 0
        error('signal:wfdbChecksum', 'Checksum mismatch on signal %d of %s', k, dat);
    end
    if ~isnan(initval(k)) && adc(k, 1) ~= initval(k)
        error('signal:wfdbChecksum', 'Initial value mismatch on signal %d of %s', k, dat);
    end
end

rec = struct('name', head(1), 'fs', fs, 'names', names, ...
             'sig', (adc' - baseline) ./ gain);
end

% ----------------------------------------------------------------------
function [gain, baseline, units] = parse_gain(field, adczero)
% "1000.0(0)/mV" -> gain 1000, baseline 0, units mV. The baseline defaults
% to adczero and the units to mV when they are omitted (WFDB header format).
% Plain string splitting rather than a regular expression: MATLAB's regexp
% handles optional groups differently from other engines.
f = char(field);
units = "mV";
slash = find(f == '/', 1);
if ~isempty(slash)
    units = string(f(slash+1:end));
    f = f(1:slash-1);
end
baseline = adczero;
open = find(f == '(', 1);
if ~isempty(open)
    close = find(f == ')', 1, 'last');
    if isempty(close) || close ~= numel(f)
        error('signal:wfdbHeader', 'Cannot read gain field "%s"', field);
    end
    baseline = str2double(f(open+1:close-1));
    f = f(1:open-1);
end
gain = str2double(f);
if ~(isfinite(gain) && gain ~= 0 && isfinite(baseline))
    error('signal:wfdbHeader', 'Gain missing or invalid in "%s"', field);
end
end
