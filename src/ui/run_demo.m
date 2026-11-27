function run_demo(doPlot)
%RUN_DEMO End-to-end smoke run: generate -> detect -> rhythm -> alarm.
%   RUN_DEMO()      prints a one-line summary
%   RUN_DEMO(true)  also plots the generated signal and the detected peaks
%
%   This is the "does the skeleton still work" check before every merge.

if nargin < 1 || isempty(doPlot), doPlot = false; end

cfg = config();
[s, truth] = generate_ecg(10, 75, "normal", cfg);
beats  = detect_qrs(s, cfg);
rhythm = rhythm_rules(beats, cfg, s.t(end));
[st, events] = alarm_update(struct([]), rhythm, cfg, s.t(end)); %#ok<ASGLU>
advisory = classify_ecg(s, cfg);

fprintf('beats=%d  hr=%.1f  rhythm=%s  alarm="%s"  advisory=%s\n', ...
    beats.n, rhythm.hr, rhythm.label, st.cause, advisory.class);

if doPlot && beats.n > 0
    figure('Name', 'run_demo');
    plot(s.t, s.ecg, 'b'); hold on;
    plot(beats.t_R, interp1(s.t, s.ecg, beats.t_R), 'ro');
    xlabel('t [s]'); ylabel('ECG [mV]'); grid on;
    title(sprintf('synthetic ECG, %d beats detected (truth: %d)', ...
        beats.n, numel(truth.t_R)));
end
end
