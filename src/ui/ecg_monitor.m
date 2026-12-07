function app = ecg_monitor(varargin)
%ECG_MONITOR Bedside ECG monitor for the demo (SIMULATION).
%   APP = ECG_MONITOR() opens the monitor as a physician.
%   APP = ECG_MONITOR('Role', 'patient')
%
%   Name-value options
%     'Role'      physician (default) | nurse | paramedic | patient | relative
%     'Visible'   'on' (default) | 'off'   (used by the headless tests)
%     'AutoStart' true (default) | false   start the 25 Hz timer
%     'LockRole'  false (default) | true   hide the role selector
%
%   What this screen is
%     A running bedside monitor, not a plot: scrolling waveform with the
%     ECG paper grid, sweep speed and gain, heart rate, rhythm, signal
%     quality, an alarm banner with priority colour and shape, an audible
%     alarm that differs by priority, acknowledge and silence, freeze and
%     scroll-back, a role login, a start-up self-test and an append-only
%     event log with CSV export.
%
%   Every measurement on screen comes from one pipeline - SESSION_STEP calls
%   the same beat detection that the alarm manager uses (SR-07) - and the
%   classifier appears only as an advisory badge (SR-13). The screen never
%   computes a threshold: the values come from CONFIG (NFR-05).
%
%   Traceability: FR-03, FR-04, FR-05, FR-06, FR-09, FR-10, FR-11, FR-12,
%   FR-13, FR-14, FR-15, FR-17, FR-18, FR-19, SR-01, SR-02, SR-04, SR-05,
%   SR-06, SR-07, SR-08, SR-09, SR-10, SR-12, SR-13.
%
%   See also SESSION_INIT, SESSION_STEP, ACCESS_POLICY, ALARM_TONE.

p = inputParser;
addParameter(p, 'Role', 'physician');
addParameter(p, 'Visible', 'on');
addParameter(p, 'AutoStart', true);
addParameter(p, 'LockRole', false);
parse(p, varargin{:});

cfg = config();
st  = session_init(cfg, 'WallClock', true);

%% --------------------------------------------------------------- colours
bg   = [0.05 0.07 0.09];
fg   = [0.90 0.94 0.95];
dim  = [0.55 0.63 0.66];
grn  = [0.20 1.00 0.40];
btn  = [0.16 0.21 0.25];
cold = struct('high', [0.78 0.08 0.08], 'med', [0.93 0.62 0.05], ...
              'low', [0.10 0.50 0.58], 'ok', [0.10 0.42 0.20]);

%% ------------------------------------------------------------------ start
% FR-18: prove the configuration, the source, the display and the sound
% before the monitor is allowed to claim it is monitoring.
interactive = strcmpi(p.Results.Visible, 'on');
st.selftest = self_test(cfg, 'Interactive', interactive);
st.sup.selftestPassed = st.selftest.critical;

%% --------------------------------------------------------------------- UI
fig = uifigure('Name', 'SCS-ECG Monitor - SIMULATION', ...
    'Position', [60 50 1220 780], 'Color', bg, ...
    'CloseRequestFcn', @(~,~) closeApp());

root = uigridlayout(fig, [4 1]);
root.RowHeight = {40, 62, '1x', 26};
root.RowSpacing = 4;
root.Padding = [6 6 6 6];
root.BackgroundColor = bg;

% --- row 1: harness bar, role login -------------------------------------
top = uigridlayout(root, [1 5]);
top.Layout.Row = 1;
top.ColumnWidth = {'1x', 170, 200, 120, 80};
top.Padding = [2 0 2 0];
top.BackgroundColor = [0.09 0.12 0.15];

titleLbl = uilabel(top, 'Text', ...
    'SCS-ECG   Medical Digital Twin   |   SIMULATION', ...
    'FontColor', fg, 'FontWeight', 'bold', 'FontSize', 14);
titleLbl.Layout.Column = 1;

patientLbl = uilabel(top, 'Text', 'PATIENT  SIM-001', 'FontColor', dim, ...
    'FontWeight', 'bold');
patientLbl.Layout.Column = 2;

roleLbl = uilabel(top, 'Text', 'ROLE (simulated login)', 'FontColor', dim, ...
    'HorizontalAlignment', 'right');
roleLbl.Layout.Column = 3;
roleDD = uidropdown(top, ...
    'Items', {'Physician','Nurse','Paramedic','Patient','Relative'}, ...
    'Value', 'Physician', 'ValueChangedFcn', @(s,~) applyRole(lower(s.Value)));
roleDD.Layout.Column = 4;

clockLbl = uilabel(top, 'Text', '--:--:--', 'FontColor', dim, ...
    'HorizontalAlignment', 'right');
clockLbl.Layout.Column = 5;

if p.Results.LockRole
    roleLbl.Visible = 'off';
    roleDD.Visible  = 'off';
end

% --- row 2: alarm banner (FR-09, SR-08) ---------------------------------
bannerLbl = uilabel(root, 'Text', '', 'HorizontalAlignment', 'center', ...
    'FontWeight', 'bold', 'FontSize', 20, 'FontColor', [1 1 1], ...
    'BackgroundColor', cold.ok);
bannerLbl.Layout.Row = 2;

% --- row 3: body --------------------------------------------------------
body = uigridlayout(root, [1 2]);
body.Layout.Row = 3;
body.ColumnWidth = {'1x', 340};
body.ColumnSpacing = 6;
body.Padding = [0 0 0 0];
body.BackgroundColor = bg;

left = uigridlayout(body, [5 1]);
left.Layout.Column = 1;
left.RowHeight = {96, '1x', 44, 44, 44};
left.RowSpacing = 4;
left.Padding = [0 0 0 0];
left.BackgroundColor = bg;

% vitals strip
vit = uigridlayout(left, [1 5]);
vit.Layout.Row = 1;
vit.ColumnWidth = {190, 52, 250, '1x', 120};
vit.Padding = [0 0 0 0];
vit.BackgroundColor = bg;

hrLbl = uilabel(vit, 'Text', '--', 'FontSize', 58, 'FontWeight', 'bold', ...
    'FontColor', grn, 'HorizontalAlignment', 'right');
hrLbl.Layout.Column = 1;
bpmLbl = uilabel(vit, 'Text', 'bpm', 'FontColor', dim, 'FontSize', 15);
bpmLbl.Layout.Column = 2;

rhyBox = uigridlayout(vit, [2 1]);
rhyBox.Layout.Column = 3;
rhyBox.Padding = [6 4 0 4];
rhyBox.RowHeight = {30, 22};
rhyBox.BackgroundColor = bg;
rhythmLbl = uilabel(rhyBox, 'Text', 'rhythm: --', 'FontColor', fg, ...
    'FontSize', 19, 'FontWeight', 'bold');
rhythmLbl.Layout.Row = 1;
qualityLbl = uilabel(rhyBox, 'Text', 'signal: --', 'FontColor', dim, ...
    'FontSize', 13);
qualityLbl.Layout.Row = 2;

advLbl = uilabel(vit, 'Text', 'advisory: --', 'FontColor', [0.75 0.72 0.45], ...
    'FontSize', 12, 'WordWrap', 'on');
advLbl.Layout.Column = 4;

leadLbl = uilabel(vit, 'Text', 'LEAD II', 'FontColor', dim, ...
    'FontSize', 14, 'FontWeight', 'bold', 'HorizontalAlignment', 'right');
leadLbl.Layout.Column = 5;

% waveform
ax = uiaxes(left);
ax.Layout.Row = 2;
ax.Toolbar.Visible = 'off';
try disableDefaultInteractivity(ax); catch, end %#ok<NOCOM>
ax.Box = 'on';
ax.Color = [0.01 0.03 0.02];
ax.XColor = [0.35 0.45 0.40];
ax.YColor = [0.35 0.45 0.40];
ax.FontSize = 9;
ax.XLim = [0 display_seconds(cfg)];
ax.YLim = [-1.0 1.5] * 10 / cfg.gain;
hold(ax, 'on');
gridLines = gobjects(0);
traceH = plot(ax, nan, nan, '-', 'LineWidth', 1.3, 'Color', grn);

% history strip (FR-15)
hist = uigridlayout(left, [1 4]);
hist.Layout.Row = 3;
hist.ColumnWidth = {120, '1x', 230, 190};
hist.Padding = [0 0 0 0];
hist.BackgroundColor = bg;
freezeBtn = uibutton(hist, 'Text', 'Freeze', 'BackgroundColor', btn, ...
    'FontColor', fg, 'FontWeight', 'bold', 'ButtonPushedFcn', @(~,~) toggleFreeze());
freezeBtn.Layout.Column = 1;
slider = uislider(hist, 'Limits', [-1 0], 'Value', 0, ...
    'MajorTicks', [], 'MinorTicks', [], ...
    'ValueChangingFcn', @(~, e) scrollTo(-e.Value), ...
    'ValueChangedFcn',  @(s, ~) scrollTo(-s.Value));
slider.Layout.Column = 2;
histLbl = uilabel(hist, 'Text', '', 'FontColor', dim, 'FontSize', 12);
histLbl.Layout.Column = 3;
speedLbl = uilabel(hist, 'Text', '', 'FontColor', dim, 'FontSize', 12, ...
    'HorizontalAlignment', 'right');
speedLbl.Layout.Column = 4;

% alarm actions
act = uigridlayout(left, [1 4]);
act.Layout.Row = 4;
act.ColumnWidth = {150, 150, '1x', 300};
act.Padding = [0 0 0 0];
act.BackgroundColor = bg;
ackBtn = uibutton(act, 'Text', 'Acknowledge', 'BackgroundColor', btn, ...
    'FontColor', fg, 'FontWeight', 'bold', 'Enable', 'off', ...
    'ButtonPushedFcn', @(~,~) doAck());
ackBtn.Layout.Column = 1;
silBtn = uibutton(act, 'Text', 'Silence', 'BackgroundColor', btn, ...
    'FontColor', fg, 'FontWeight', 'bold', 'Enable', 'off', ...
    'ButtonPushedFcn', @(~,~) doSilence());
silBtn.Layout.Column = 2;
alarmCountLbl = uilabel(act, 'Text', '', 'FontColor', dim, 'FontSize', 12);
alarmCountLbl.Layout.Column = 4;

% scenario harness (UC-08)
scn = uigridlayout(left, [1 9]);
scn.Layout.Row = 5;
scn.Padding = [0 0 0 0];
scn.ColumnSpacing = 3;
scn.BackgroundColor = bg;
scnNames = {'Normal','Brady','Tachy','Irregular','PVC','VF','Asystole', ...
            'Lead-off','Noisy'};
scnKeys  = {'normal','bradycardia','tachycardia','irregular','pvc','vf', ...
            'asystole','lead_off','noisy'};
scnBtns  = gobjects(1, numel(scnKeys));
for i = 1:numel(scnKeys)
    scnBtns(i) = uibutton(scn, 'Text', scnNames{i}, 'BackgroundColor', btn, ...
        'FontColor', fg, 'ButtonPushedFcn', @(~,~) setScenario(scnKeys{i}));
end

% --- right column -------------------------------------------------------
right = uigridlayout(body, [3 1]);
right.Layout.Column = 2;
right.RowHeight = {58, 252, '1x'};
right.RowSpacing = 6;
right.Padding = [0 0 0 0];
right.BackgroundColor = bg;

selfLbl = uilabel(right, 'Text', '', 'FontColor', fg, 'FontSize', 12, ...
    'WordWrap', 'on', 'BackgroundColor', [0.09 0.12 0.15], ...
    'VerticalAlignment', 'center');
selfLbl.Layout.Row = 1;

% settings (FR-04, SR-03, SR-04)
setPnl = uipanel(right, 'Title', 'Settings', 'BackgroundColor', [0.09 0.12 0.15], ...
    'ForegroundColor', fg, 'FontWeight', 'bold', 'FontSize', 12);
setPnl.Layout.Row = 2;
setGrid = uigridlayout(setPnl, [5 2]);
setGrid.RowHeight = {32, 32, 32, 32, 32};
setGrid.ColumnWidth = {'1x', 130};
setGrid.Padding = [8 4 8 4];
setGrid.BackgroundColor = [0.09 0.12 0.15];

uilabel(setGrid, 'Text', 'Low HR limit [bpm]', 'FontColor', fg);
lowSp = uispinner(setGrid, 'Limits', [30 100], 'Step', 1, ...
    'Value', cfg.hr_low, 'ValueChangedFcn', @(s,~) changeSetting('hr_low', s.Value));
lowSp.Layout.Column = 2;

uilabel(setGrid, 'Text', 'High HR limit [bpm]', 'FontColor', fg);
highSp = uispinner(setGrid, 'Limits', [100 250], 'Step', 1, ...
    'Value', cfg.hr_high, 'ValueChangedFcn', @(s,~) changeSetting('hr_high', s.Value));
highSp.Layout.Column = 2;

uilabel(setGrid, 'Text', 'Sweep speed [mm/s]', 'FontColor', fg);
sweepDD = uidropdown(setGrid, 'Items', {'12.5','25','50'}, 'Value', '25', ...
    'ValueChangedFcn', @(s,~) changeSetting('sweep_speed', str2double(s.Value)));
sweepDD.Layout.Column = 2;

uilabel(setGrid, 'Text', 'Gain [mm/mV]', 'FontColor', fg);
gainDD = uidropdown(setGrid, 'Items', {'5','10','20'}, 'Value', '10', ...
    'ValueChangedFcn', @(s,~) changeSetting('gain', str2double(s.Value)));
gainDD.Layout.Column = 2;

uilabel(setGrid, 'Text', 'Silence time [s]', 'FontColor', fg);
silSp = uispinner(setGrid, 'Limits', [30 300], 'Step', 10, ...
    'Value', cfg.silence_time, 'ValueChangedFcn', @(s,~) changeSetting('silence_time', s.Value));
silSp.Layout.Column = 2;

% event log + export (FR-14, FR-17)
evtPnl = uipanel(right, 'Title', 'Event log', 'BackgroundColor', [0.09 0.12 0.15], ...
    'ForegroundColor', fg, 'FontWeight', 'bold', 'FontSize', 12);
evtPnl.Layout.Row = 3;
evtGrid = uigridlayout(evtPnl, [2 1]);
evtGrid.RowHeight = {'1x', 32};
evtGrid.Padding = [6 4 6 6];
evtGrid.BackgroundColor = [0.09 0.12 0.15];
evtTable = uitable(evtGrid, 'ColumnName', {'Time','Event','Cause','Prio','Role'}, ...
    'RowName', {}, 'ColumnWidth', {48, 74, 'auto', 42, 62}, 'FontSize', 11, ...
    'Data', cell(0, 5));
exportBtn = uibutton(evtGrid, 'Text', 'Export log (CSV)', ...
    'BackgroundColor', btn, 'FontColor', fg, 'FontWeight', 'bold', ...
    'ButtonPushedFcn', @(~,~) exportLog());
exportBtn.Layout.Row = 2;

% --- row 4: simulation footer (SR-10) -----------------------------------
footerLbl = uilabel(root, 'Text', ...
    'SIMULATION - NOT FOR CLINICAL USE. Synthetic signals only. Not a medical device.', ...
    'HorizontalAlignment', 'center', 'FontColor', [1 0.85 0.4], ...
    'BackgroundColor', [0.16 0.12 0.03], 'FontWeight', 'bold');
footerLbl.Layout.Row = 4;

%% --------------------------------------------------------------- run
tmr = [];
pol = struct([]);
lastNLog = -1;
curF = struct([]);

applyRole(p.Results.Role);
redrawGrid();
renderSelfTest();
tick();                                  % paint the first frame
st = session_arm(st);                    % start-up is not a stall (SR-05)

if p.Results.AutoStart
    tmr = timer('ExecutionMode', 'fixedRate', 'Period', cfg.tick_s, ...
        'BusyMode', 'drop', 'Name', 'ecg_monitor', ...
        'TimerFcn', @(~,~) safeTick());
    start(tmr);
end

app = struct('fig', fig, 'tick', @tick, 'setRole', @applyRole, ...
    'setScenario', @setScenario, 'toggleFreeze', @toggleFreeze, ...
    'scrollTo', @scrollTo, 'acknowledge', @doAck, 'silence', @doSilence, ...
    'getState', @getState, 'close', @closeApp, ...
    'h', struct('banner', bannerLbl, 'footer', footerLbl, 'ax', ax, ...
                'trace', traceH, 'table', evtTable, 'roleDD', roleDD));

%% ===================================================== nested functions ==

    function safeTick()
        try
            tick();
        catch ME
            if ~isempty(tmr) && isvalid(tmr), stop(tmr); end
            warning('ecg_monitor:tick', '%s', ME.message);
        end
    end

    function tick()
        if ~isvalid(fig), return; end
        [st, curF] = session_step(st, st.cfg, toc(st.clock));
        applyFrame(curF);
    end

    % ------------------------------------------------------------ rendering
    function applyFrame(f)
        dispS = display_seconds(st.cfg);

        % waveform: fixed grid, moving trace
        if f.quality == "NO_SIGNAL"
            set(traceH, 'XData', nan, 'YData', nan);
        else
            set(traceH, 'XData', f.t - f.t(1), 'YData', f.ecg);
        end

        if isnan(f.hr)
            hrLbl.Text = '---';
        else
            hrLbl.Text = sprintf('%d', round(f.hr));
        end

        if pol.showRhythm
            rhythmLbl.Text = "rhythm: " + label_text(f);
        else
            rhythmLbl.Text = 'status: monitoring';
        end
        qualityLbl.Text = "signal: " + quality_text(f.quality);

        if pol.showRhythm
            if f.advisory.class == "unknown" && f.advisory.confidence == 0
                advLbl.Text = 'advisory: n/a (classifier not trained)';
            elseif f.advisory.od
                advLbl.Text = 'advisory: discarded (signal unusable)';
            else
                advLbl.Text = sprintf('advisory: %s (%.0f%%)', ...
                    f.advisory.class, 100*f.advisory.confidence);
            end
        else
            advLbl.Text = '';
        end

        if pol.showGrid
            ax.Title.String = axes_title(dispS, f);
            ax.Title.Color  = [0.6 0.75 0.68];
            ax.Title.FontSize = 11;
        else
            ax.Title.String = '';           % SR-08: no technical text
        end

        renderBanner(f);

        ackBtn.Enable = onoff(pol.showAck && f.active && ~st.alarm.acknowledged);
        silBtn.Enable = onoff(pol.showAck && f.active && f.audible);

        if isempty(f.alarms)
            alarmCountLbl.Text = '';
        elseif numel(f.alarms) == 1
            alarmCountLbl.Text = '1 active alarm';
        else
            alarmCountLbl.Text = sprintf('%d active alarms', numel(f.alarms));
        end

        freezeBtn.Text = ternary(f.frozen, 'Resume live', 'Freeze');
        if f.frozen
            histLbl.Text = sprintf('%.0f s back - alarms still running', ...
                f.scrollBack + dispS);
        else
            histLbl.Text = '';
        end

        speedLbl.Text = sprintf('%g mm/s    %g mm/mV', ...
            st.cfg.sweep_speed, st.cfg.gain);

        clockLbl.Text = char(datetime('now', 'Format', 'HH:mm:ss'));

        if f.nLog ~= lastNLog
            lastNLog = f.nLog;
            evtTable.Data = event_log_table(f.log);
            if ~isempty(f.log)
                evtTable.Data = last_rows(evtTable.Data, 40);
            end
        end

        % FR-09, FR-10: the sound follows the decision of the session.
        switch f.audio.cmd
            case "play"
                try
                    alarm_audio_apply("play", f.audio.y, f.audio.fs, ...
                        f.audio.priority);
                catch
                    % No audio device: the visual alarm is already on screen.
                end
            case "stop"
                alarm_audio_stop(st.cfg);
        end

        if strcmpi(p.Results.Visible, 'on'), drawnow limitrate; end
    end

    function txt = label_text(f)
        txt = upper(f.label);
        if f.suppressed
            txt = "UNRELIABLE";
        end
    end

    function t = axes_title(dispS, f)
        if f.frozen
            t = sprintf('FROZEN  -  %.0f s before now', f.scrollBack + dispS);
        elseif f.quality == "NO_SIGNAL"
            t = 'NO SIGNAL';
        elseif f.quality == "LEAD_OFF"
            t = 'LEAD OFF  -  check electrodes';
        else
            t = sprintf('LIVE  -  Lead II  -  %d s window', round(dispS));
        end
    end

    function renderBanner(f)
        if ~pol.showAlarmDetail
            % SR-08: no cause, no priority, no diagnosis in a lay view.
            if f.active
                bannerLbl.Text = 'Monitoring - staff have been notified';
                bannerLbl.BackgroundColor = cold.med;
                bannerLbl.FontColor = [0 0 0];
            else
                bannerLbl.Text = 'Monitoring - everything is being watched';
                bannerLbl.BackgroundColor = cold.ok;
                bannerLbl.FontColor = [1 1 1];
            end
            return;
        end

        if ~f.active
            bannerLbl.Text = 'MONITORING  -  no active alarm';
            bannerLbl.BackgroundColor = cold.ok;
            bannerLbl.FontColor = [1 1 1];
            return;
        end

        switch f.priority
            case 1, icon = char(9650); col = cold.high; tcol = [1 1 1];
            case 2, icon = char(9670); col = cold.med;  tcol = [0 0 0];
            otherwise, icon = char(9679); col = cold.low; tcol = [1 1 1];
        end

        txt = sprintf('%s %s   %s', icon, prio_name(f.priority), upper(f.text));
        if ~isempty(f.others)
            txt = sprintf('%s   (+ %s)', txt, strjoin(cellstr(upper(f.others)), ', '));
        end
        if isfinite(st.alarm.silenced_until) && st.alarm.silenced_until > f.tNow
            txt = sprintf('%s   [SILENCED - RE-SOUNDS IN %d s]', txt, round(f.remaining));
        elseif st.alarm.acknowledged
            txt = sprintf('%s   [ACKNOWLEDGED]', txt);
        end

        % FR-09: flash while nobody has dealt with the alarm.
        if ~f.silenced && mod(floor(f.tNow * 2), 2) == 1
            col = min(1, col * 0.65 + 0.35);
        end

        bannerLbl.Text = txt;
        bannerLbl.BackgroundColor = col;
        bannerLbl.FontColor = tcol;
    end

    function renderSelfTest()
        if st.selftest.critical
            txt = 'SELF-TEST: PASS - display, sound, source, configuration';
            if ~st.selftest.audio
                txt = 'SELF-TEST: PASS - ALARM AUDIO UNAVAILABLE (visual alarm only)';
            end
            selfLbl.FontColor = [0.55 0.95 0.65];
        else
            txt = "SELF-TEST FAILED: " + strjoin(cellstr(st.selftest.failed), ', ');
            selfLbl.FontColor = [1 0.4 0.4];
        end
        selfLbl.Text = txt;
    end

    % --------------------------------------------------------------- input
    function applyRole(name)
        st = session_role(st, name);
        pol = access_policy(name);
        roleDD.Value = [upper(pol.role(1)) pol.role(2:end)];

        ackBtn.Visible = onoff(pol.showAck);
        silBtn.Visible = onoff(pol.showAck);
        hist.Visible = onoff(pol.showFreeze);
        freezeBtn.Visible = onoff(pol.showFreeze);
        slider.Visible = onoff(pol.showScroll);
        histLbl.Visible = onoff(pol.showFreeze);
        speedLbl.Visible = onoff(pol.showGrid);
        advLbl.Visible = onoff(pol.showRhythm);
        rhyBox.Visible = onoff(pol.showRhythm);
        qualityLbl.Visible = onoff(pol.showRhythm);
        leadLbl.Visible = onoff(pol.showGrid);
        for i = 1:numel(scnBtns), scnBtns(i).Visible = onoff(pol.canRunScenario); end
        evtPnl.Visible = onoff(pol.showEvents);
        exportBtn.Visible = onoff(pol.canExport);
        setPnl.Visible = onoff(pol.canConfigureLimits || pol.canConfigureDisplay);
        lowSp.Enable = onoff(pol.canConfigureLimits);
        highSp.Enable = onoff(pol.canConfigureLimits);
        silSp.Enable = onoff(pol.canConfigureLimits);
        sweepDD.Enable = onoff(pol.canConfigureDisplay);
        gainDD.Enable = onoff(pol.canConfigureDisplay);

        left.RowHeight = {ternary(pol.showRhythm, 96, 84), '1x', ...
            rowsize(pol.showFreeze, 44), rowsize(pol.showAck, 44), ...
            rowsize(pol.canRunScenario, 44)};
        showSettings = pol.canConfigureLimits || pol.canConfigureDisplay;
        body.ColumnWidth = {'1x', rowsize(pol.showEvents || showSettings, 340)};
        hrLbl.FontSize = pol.hrFont;
        bannerLbl.FontSize = pol.bannerFont;

        redrawGrid();
        if ~pol.showGrid
            % SR-08: a lay view gets a calm trace, not a measuring instrument.
            ax.XTick = []; ax.YTick = [];
            ax.XColor = backgroundColor(); ax.YColor = backgroundColor();
            ax.Title.String = '';
        end
        if ~isempty(curF), applyFrame(curF); end
    end

    function redrawGrid()
        delete(gridLines(isvalid(gridLines)));
        d    = display_seconds(st.cfg);
        xMin = 1 / st.cfg.sweep_speed;        % 1 mm
        yMin = 1 / st.cfg.gain;               % 1 mm
        yl   = [-1.0 1.5] * 10 / st.cfg.gain;

        minorC = [0.10 0.20 0.16];
        majorC = [0.20 0.36 0.28];
        lines  = gobjects(0);

        x = 0;
        while x <= d + eps
            if is_major(x, 5*xMin)
                c = majorC;
            else
                c = minorC;
            end
            lines(end+1) = plot(ax, [x x], yl, '-', 'Color', c); %#ok<AGROW>
            x = x + xMin;
        end
        y = ceil(yl(1)/yMin)*yMin;
        while y <= yl(2) + eps
            if is_major(y, 5*yMin)
                c = majorC;
            else
                c = minorC;
            end
            lines(end+1) = plot(ax, [0 d], [y y], '-', 'Color', c); %#ok<AGROW>
            y = y + yMin;
        end
        gridLines = lines;
        uistack(traceH, 'top');

        ax.XLim = [0 d];
        ax.YLim = yl;
        ax.XTick = 0:5*xMin:d;
        ax.YTick = -1:0.5:1.5;
    end

    function changeSetting(name, value)
        [st, ok, msg] = session_setting(st, name, value);
        if ~ok
            % SR-03: rejected, old value kept. Never a modal dialog: it
            % would block the 25 Hz loop and delay alarms.
            selfLbl.Text = "CONFIG REJECTED (" + string(name) + "): " + string(msg);
            selfLbl.FontColor = [1 0.45 0.45];
            lowSp.Value  = st.cfg.hr_low;
            highSp.Value = st.cfg.hr_high;
            sweepDD.Value = num2str(st.cfg.sweep_speed);
            gainDD.Value  = num2str(st.cfg.gain);
            return;
        end
        renderSelfTest();
        redrawGrid();
    end

    function setScenario(name)
        st = session_scenario(st, name);
        tick();
    end

    function doAck()
        st = session_ack(st);
        tick();
    end

    function doSilence()
        st = session_silence(st);
        tick();
    end

    function toggleFreeze()
        if ~pol.showFreeze, return; end
        st = session_freeze(st);
        if st.freeze
            slider.Limits = [-max(1, st.cfg.history_s - display_seconds(st.cfg)) 0];
            slider.Value  = 0;
        end
    end

    function scrollTo(back)
        st = session_scroll(st, back);
    end

    function exportLog()
        [file, path] = uiputfile('*.csv', 'Export event log', 'ecg_event_log.csv');
        if isequal(file, 0), return; end
        event_log_export(st.log, fullfile(path, file));
        selfLbl.Text = sprintf('Event log exported: %d records', numel(st.log));
        selfLbl.FontColor = [0.55 0.95 0.65];
    end

    % --------------------------------------------------------------- misc
    function s = getState()
        s = struct('role', st.role, 'scenario', st.scenario, ...
            'frozen', st.freeze, 'hr', st.hr, 'quality', st.quality, ...
            'alarmActive', st.alarm.active, 'alarmCause', st.alarm.cause, ...
            'alarmText', st.alarm.text, 'alarmAudible', st.alarm.audible, ...
            'alarmPriority', st.alarm.priority, 'nAlarms', numel(st.alarm.alarms), ...
            'nLog', numel(st.log), 'stallCount', st.sup.stallCount, ...
            'bannerText', bannerLbl.Text, ...
            'footerText', footerLbl.Text, 't', st.t, ...
            'selftest', st.selftest, 'alarm', st.alarm);
    end

    function closeApp()
        if ~isempty(tmr) && isvalid(tmr), stop(tmr); delete(tmr); end
        alarm_audio_stop(st.cfg);
        if isvalid(fig), delete(fig); end
    end
end

%% ============================================================ local helpers
function s = onoff(tf)
if tf, s = 'on'; else, s = 'off'; end
end

function v = rowsize(tf, v0)
if tf, v = v0; else, v = 0; end
end

function out = ternary(cond, a, b)
if cond, out = a; else, out = b; end
end

function tf = is_major(v, step)
tf = abs(v/step - round(v/step)) < 1e-6;
end

function c = backgroundColor()
c = [0.01 0.03 0.02];
end

function s = prio_name(p)
switch p
    case 1, s = 'HIGH  ';
    case 2, s = 'MEDIUM';
    case 3, s = 'LOW   ';
    otherwise, s = '';
end
end

function s = quality_text(q)
switch string(q)
    case "GOOD",      s = 'GOOD';
    case "POOR",      s = 'POOR';
    case "LEAD_OFF",  s = 'LEAD OFF';
    case "NO_SIGNAL", s = 'NO SIGNAL';
    otherwise,        s = char(string(q));
end
end

function rows = last_rows(rows, n)
if size(rows, 1) > n
    rows = rows(1:n, :);
end
end
