function ann = read_atr(file)
%READ_ATR Read a WFDB annotation file (.atr), e.g. the MIT-BIH beat markers.
%   ANN = READ_ATR(FILE) returns ANN.sample (0-based sample index) and
%   ANN.code (WFDB annotation code: 1 = normal beat, 5 = PVC, 12 = paced,
%   28 = rhythm change, ...). Text notes are skipped.
%
%   The format is the WFDB annotation byte-pair stream: each 16-bit word
%   carries a 10-bit sample difference in its low bits and a 6-bit annotation
%   code in its top bits (code = byte1 >> 2). Codes above 59 are not
%   annotations but fields attached to the previous one (skip, number,
%   subtype, channel, text) and must be consumed to stay aligned. This
%   follows the reference reader (WFDB `proc_ann_bytes`) and is checked
%   against it on real records.
%
%   See also READ_MITBIH, MITBIH_BEATS.

fid = fopen(file, 'r', 'ieee-le');
if fid < 0
    error('mitbih:openFailed', 'cannot open "%s"', file);
end
bytes = fread(fid, inf, 'uint8=>double');
fclose(fid);

nPairs = floor(numel(bytes) / 2);
if nPairs < 2
    ann = struct('sample', zeros(0,1), 'code', zeros(0,1));
    return;
end
pairs = reshape(bytes(1:2*nPairs), 2, nPairs)';

sample = 0;
outS = zeros(nPairs, 1);
outC = zeros(nPairs, 1);
n = 0;
k = 1;

while k <= nPairs
    diff = 0;

    % A "skip" field (code 59) carries a 32-bit gap before the next one.
    while k <= nPairs && bitshift(pairs(k,2), -2) == 59
        if k + 2 > nPairs, break; end
        p1 = pairs(k+1, :); p2 = pairs(k+2, :);
        skip = p1(1)*2^16 + p1(2)*2^24 + p2(1) + p2(2)*2^8;
        if skip > 2^31 - 1, skip = skip - 2^32; end
        diff = diff + skip;
        k = k + 3;
    end
    if k > nPairs, break; end

    b0 = pairs(k,1); b1 = pairs(k,2);
    diff  = diff + b0 + 256*bitand(b1, 3);
    sample = sample + diff;
    code   = bitshift(b1, -2);
    k = k + 1;

    % Extra fields belong to the annotation just read.
    while k <= nPairs
        extra = bitshift(pairs(k,2), -2);
        if extra <= 59, break; end
        switch extra
            case 63                       % text: length in the next low byte
                if k > nPairs, break; end
                len = pairs(k,1);
                k = k + 1 + floor((len + 1) / 2);
            otherwise                     % 60 number, 61 subtype, 62 channel
                k = k + 1;
        end
    end

    if k > nPairs && code == 0
        break;
    end
    n = n + 1;
    outS(n) = sample;
    outC(n) = code;
end

ann = struct('sample', outS(1:n), 'code', outC(1:n));
end
