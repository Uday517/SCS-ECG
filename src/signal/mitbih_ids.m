function ids = mitbih_ids(split)
%MITBIH_IDS The AAMI EC57 evaluation split of the MIT-BIH database.
%   IDS = MITBIH_IDS()        all 44 evaluated records
%   IDS = MITBIH_IDS('tune')  the 22 training-set records (DS1)
%   IDS = MITBIH_IDS('test')  the 22 test-set records (DS2)
%
%   Records 102, 104, 107 and 217 are excluded by the AAMI recommendation
%   (paced rhythms, not a QRS-detection problem). The split is the published
%   one, not a split of ours: parameters are chosen on DS1 and the score that
%   is reported comes from DS2, which is untouched during tuning. That is the
%   same train/test discipline the classifier uses with the PTB-XL folds.
%
%   See also MITBIH_VALIDATE, MITBIH_FETCH.

ds1 = [101 106 108 109 112 114 115 116 118 119 122 124 ...
       201 203 205 207 208 209 215 220 223 230];
ds2 = [100 103 105 111 113 117 121 123 200 202 210 212 ...
       213 214 219 221 222 228 231 232 233 234];

if nargin < 1 || isempty(split), split = 'all'; end

switch lower(string(split))
    case "tune", ids = ds1;
    case "test", ids = ds2;
    case "all",  ids = [ds1 ds2];
    otherwise
        error('mitbih:split', 'split must be tune, test or all');
end
end
