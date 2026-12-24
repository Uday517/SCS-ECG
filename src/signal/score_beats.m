function m = score_beats(det, ref, tol)
%SCORE_BEATS Beat-detection score with the AAMI EC57 matching rule.
%   M = SCORE_BEATS(DET, REF, TOL) matches every reference beat to at most
%   one detection within TOL samples (both in the same sample index base).
%   Returns
%       m.tp, m.fp, m.fn   counts
%       m.se               sensitivity  TP/(TP+FN)  "of the real beats"
%       m.ppv              positive predictive value TP/(TP+FP)  "not invented"
%       m.f1               2*Se*PPV/(Se+PPV), for one-line comparison
%
%   The window is 150 ms in the evaluation (AAMI EC57), i.e. about 37
%   samples at 250 Hz. A detection may only be used once, so a detector that
%   fires twice on one complex scores one true and one false detection.
%
%   See also MITBIH_BEATS, MITBIH_VALIDATE.

if nargin < 3 || isempty(tol), tol = 1; end

det = sort(det(:));
ref = sort(ref(:));
used = false(numel(det), 1);
tp = 0;

for i = 1:numel(ref)
    if isempty(det), break; end
    [d, j] = min(abs(det - ref(i)));
    if d <= tol && ~used(j)
        used(j) = true;
        tp = tp + 1;
    end
end

fp = sum(~used);
fn = numel(ref) - tp;

m = struct('tp', tp, 'fp', fp, 'fn', fn, ...
           'se',  tp / max(tp + fn, 1), ...
           'ppv', tp / max(tp + fp, 1));
m.f1 = 2*m.se*m.ppv / max(m.se + m.ppv, eps);
end
