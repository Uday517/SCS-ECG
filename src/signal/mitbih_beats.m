function [ref, kinds] = mitbih_beats(ann)
%MITBIH_BEATS Beat annotations from a WFDB annotation stream.
%   [REF, KINDS] = MITBIH_BEATS(ANN) keeps the annotations that mark a
%   heartbeat and drops rhythm changes, comments and text notes. REF is the
%   sample index (0-based, as in the file); KINDS names the beat class.
%
%   WFDB beat codes (the ones that occur in MIT-BIH):
%     1 NORMAL, 2 LBBB, 3 RBBB, 4 ABERRANT, 5 PVC, 6 FUSION, 7 NPC,
%     8 APC, 9 SVPB, 10 VESC, 11 NESC, 13 UNKNOWN
%   Code 12 is a paced beat and 14-18 are noise, rhythm and comment marks;
%   none of them is a QRS a detector should be scored on. Records that
%   contain pacing are excluded from the evaluation entirely (AAMI EC57).
%
%   See also READ_ATR, SCORE_BEATS, MITBIH_VALIDATE.

beatCodes = [1 2 3 4 5 6 7 8 9 10 11 13];
isBeat = ismember(ann.code, beatCodes);
ref    = ann.sample(isBeat);
codes  = ann.code(isBeat);

names = containers.Map(num2cell(beatCodes), ...
    {'N','L','R','a','V','F','J','A','S','E','j','Q'});
kinds = strings(numel(codes), 1);
for k = 1:numel(codes)
    kinds(k) = names(codes(k));
end
end
