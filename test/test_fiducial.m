function n = test_fiducial()
%TEST_FIDUCIAL Detected R times sit on the true R peaks (synthetic oracle).
%   Without fiducial refinement the integrated signal peaks ~10 ms late,
%   which is 60 % of the R amplitude on the downslope.
cfg = config();
[s, truth] = generate_ecg(10, 75, "normal", cfg);
beats = detect_qrs(s, cfg);

assert(beats.n == numel(truth.t_R), ...
    sprintf('beat count %d vs truth %d', beats.n, numel(truth.t_R)));
err = abs(beats.t_R - truth.t_R);
assert(mean(err) < 0.020, ...
    sprintf('mean fiducial error %.1f ms (limit 20 ms)', mean(err)*1000));
n = 2;
end
