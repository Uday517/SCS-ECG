function fig = build_ui(cfg)
%BUILD_UI Programmatic ECG Monitor UI with live waveform, HR, and alarm status.

if nargin < 1 || isempty(cfg), cfg = config(); end

% Main window
fig = uifigure('Name', 'ECG Monitor (Simulation)', ...
    'Position', [100 100 960 560], 'Color', [0.12 0.12 0.14]);

% Mandatory simulation banner (SR-10)
uilabel(fig, 'Text', 'SIMULATION - NOT FOR CLINICAL USE', ...
    'Position', [20 520 920 28], ...
    'FontWeight', 'bold', 'FontSize', 14, ...
    'FontColor', [1 0.85 0.2], 'BackgroundColor', [0.25 0.15 0.05], ...
    'HorizontalAlignment', 'center');

% ECG Waveform Axes
ax = uiaxes(fig, 'Position', [25 140 660 360], ...
    'Color', [0.05 0.07 0.08], ...
    'XColor', [0.8 0.8 0.8], 'YColor', [0.8 0.8 0.8], ...
    'GridColor', [0.2 0.35 0.25]);
ax.Title.String = 'Lead II ECG Waveform';
ax.Title.Color  = [0.9 0.9 0.9];
xlabel(ax, 'Time [s]');
ylabel(ax, 'Amplitude [mV]');
grid(ax, 'on');

% Right-hand clinical readout panel
pnl = uipanel(fig, 'Title', 'Monitor Readouts', ...
    'Position', [705 140 235 360], ...
    'BackgroundColor', [0.16 0.16 0.19], ...
    'ForegroundColor', [0.9 0.9 0.9], 'FontWeight', 'bold');

uilabel(pnl, 'Text', 'Heart Rate (BPM):', ...
    'Position', [15 295 200 20], 'FontColor', [0.75 0.75 0.75]);
lblHR = uilabel(pnl, 'Text', '--', ...
    'Position', [15 245 200 50], 'FontSize', 36, ...
    'FontWeight', 'bold', 'FontColor', [0.2 1 0.4]);

uilabel(pnl, 'Text', 'Rhythm:', ...
    'Position', [15 205 200 20], 'FontColor', [0.75 0.75 0.75]);
lblRhythm = uilabel(pnl, 'Text', '--', ...
    'Position', [15 175 200 28], 'FontSize', 18, ...
    'FontWeight', 'bold', 'FontColor', [0.4 0.85 1]);

uilabel(pnl, 'Text', 'Alarm Status:', ...
    'Position', [15 130 200 20], 'FontColor', [0.75 0.75 0.75]);
lblAlarm = uilabel(pnl, 'Text', 'OK', ...
    'Position', [15 70 205 55], 'FontSize', 13, ...
    'FontWeight', 'bold', 'FontColor', [1 1 1], ...
    'WordWrap', 'on');

lblBeats = uilabel(pnl, 'Text', 'Detected Beats: --', ...
    'Position', [15 20 200 22], 'FontColor', [0.8 0.8 0.8]);

% Bottom Controls
uilabel(fig, 'Text', 'Scenario:', ...
    'Position', [25 85 70 22], 'FontColor', [0.9 0.9 0.9]);
ddScenario = uidropdown(fig, ...
    'Items', {'normal', 'tachy', 'brady', 'asystole', 'vf'}, ...
    'Value', 'normal', ...
    'Position', [95 85 140 24]);

uilabel(fig, 'Text', 'Target HR:', ...
    'Position', [260 85 75 22], 'FontColor', [0.9 0.9 0.9]);
spHR = uispinner(fig, 'Value', 75, 'Limits', [20 220], 'Step', 5, ...
    'Position', [335 85 80 24]);

uilabel(fig, 'Text', 'Duration [s]:', ...
    'Position', [440 85 80 22], 'FontColor', [0.9 0.9 0.9]);
spDur = uispinner(fig, 'Value', 10, 'Limits', [5 60], 'Step', 5, ...
    'Position', [520 85 70 24]);

uibutton(fig, 'Text', 'Generate & Plot ECG', ...
    'Position', [620 80 180 34], ...
    'FontWeight', 'bold', ...
    'BackgroundColor', [0.15 0.55 0.3], 'FontColor', [1 1 1], ...
    'ButtonPushedFcn', @(~,~) updatePlot());

% Run once on startup so waves appear immediately
updatePlot();

    function updatePlot()
        dur = spDur.Value;
        hrTarget = spHR.Value;
        scen = string(ddScenario.Value);

        try
            [s, truth] = generate_ecg(dur, hrTarget, scen, cfg);
            beats  = detect_qrs(s, cfg);
            rhythm = rhythm_rules(beats, cfg, s.t(end));
            [st, ~] = alarm_update(struct([]), rhythm, cfg, s.t(end));

            % Plot ECG waveform and R-peaks
            cla(ax);
            plot(ax, s.t, s.ecg, 'Color', [0.15 0.95 0.4], 'LineWidth', 1.2);
            hold(ax, 'on');
            if beats.n > 0
                rVals = interp1(s.t, s.ecg, beats.t_R);
                plot(ax, beats.t_R, rVals, 'ro', 'MarkerSize', 6, 'LineWidth', 1.2);
            end
            hold(ax, 'off');
            ax.Title.String = sprintf('Scenario: %s (%d beats detected, truth: %d)', ...
                scen, beats.n, numel(truth.t_R));

            % Update readouts
            if isnan(rhythm.hr)
                lblHR.Text = '--';
            else
                lblHR.Text = sprintf('%.0f', rhythm.hr);
            end
            lblRhythm.Text = char(rhythm.label);
            lblBeats.Text  = sprintf('Detected Beats: %d', beats.n);
            lblAlarm.Text  = char(st.cause);

            % Highlight alarm text if active
            if ~isempty(st.cause) && ~strcmpi(string(st.cause), "none") && ~strcmpi(string(st.cause), "ok")
                lblAlarm.FontColor = [1 0.3 0.3];
            else
                lblAlarm.FontColor = [0.3 1 0.5];
            end
        catch ME
            uialert(fig, ME.message, 'Simulation Error');
        end
    end
end