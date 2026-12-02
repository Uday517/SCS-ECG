function advisory = classify_ecg(segment, cfg)
%CLASSIFY_ECG Advisory ECG classification. NOT in the safety path (SR-13).
%   ADVISORY = CLASSIFY_ECG(SEGMENT, CFG)
%       advisory.class       string label or "uncertain"
%       advisory.confidence  0..1
%       advisory.forecast    predicted RR sequence (empty for now)
%       advisory.od          true when the input is out of distribution
%
%   TODO (owner: ML):
%     1. features: RR mean/SD/CV, QRS width/amplitude, P presence,
%        band powers 0.5-4 / 4-8 / 8-15 / 15-40 Hz  (section 7.6)
%     2. baseline: decision tree / random forest (Statistics Toolbox)
%     3. stronger: 1-D CNN or LSTM (Deep Learning Toolbox if licensed)
%     4. train on the PTB-XL five superclasses, folds 1-8 train / 9 val /
%        10 test; multi-label, so sigmoid + binary cross-entropy, never softmax
%     5. 1.9 % of records carry no diagnostic superclass (v1.0.3) - exclude them
%        from training and report that decision
%     6. acceptance: macro ROC-AUC (primary, the PTB-XL convention) and
%        macro-F1 >= 0.70 at threshold 0.5 (NFR-08)
%
%   This function must never raise or suppress an alarm.

if nargin < 2 || isempty(cfg), cfg = config(); end

advisory = struct('class', "unknown", 'confidence', 0, ...
                  'forecast', zeros(0,1), 'od', false);

% Out-of-distribution / invalid input: refuse to label (SR-13).
if ~strcmpi(string(segment.quality), "GOOD")
    advisory.class = "uncertain";
    advisory.od    = true;
end
end
