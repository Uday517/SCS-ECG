function app = ecg_monitor(varargin)
%ECG_MONITOR Bedside ECG monitor driven by real recordings (SIMULATION).
%   APP = ECG_MONITOR() opens the monitor as a physician.
%   APP = ECG_MONITOR('Role','nurse') opens it already logged in.
%
%   Name-value options
%     'Role'      physician (default) | nurse | rescue | patient
%     'Visible'   'on' (default) | 'off'   (used by the headless tests)
%     'AutoStart' true (default) | false
%     'LockRole'  false (default) | true
%
%   What this screen is
%     A monitor on a list of patients, not a scenario generator. Each patient
%     is a real PTB-XL recording (lead II, 10 s, looped) or, where PTB-XL has
%     no such record, a simulated asystole or fibrillation, marked as such.
%     The dataset's cardiologist label is shown beside what the deterministic
%     chain concludes; the label never reaches the alarm path (SR-11, SR-13).
%     Alarms fire from the recording itself: selecting the bradycardia
%     patient is all it takes for the alarm to sound.
%
%   Performance
%     The recordings and their cache are loaded once (DEMO_SIGNALS), the
%     session starts without generating a synthetic trace, and the ECG grid
%     is drawn once per sweep/gain setting. Switching patients is a memory
%     copy, not a download or a file parse.
%
%   Traceability: FR-02, FR-03, FR-04, FR-05, FR-06, FR-09, FR-10, FR-11,
%   FR-12, FR-13, FR-14, FR-15, FR-17, FR-18, FR-19, SR-01, SR-02, SR-04,
%   SR-05, SR-06, SR-07, SR-08, SR-09, SR-10, SR-12, SR-13.
%
%   See also DEMO_PATIENTS, DEMO_SIGNALS, ACCESS_POLICY, ALARM_TONE.

p = inputParser;
addParameter(p, 'Role', 'physician');
addParameter(p, 'Visible', 'on');
addParameter(p, 'AutoStart', true);
addParameter(p, 'LockRole', false);
parse(p, varargin{:});

cfg = config();
[patients, dataNote] = load_patients(cfg);
items = patient_items(patients);
cur = 1;

st = session_init(cfg, 'WallClock', true, 'Generate', false);
st = session_patient(st, patients(cur));
st = session_record(st, patients(cur).s, record_name(patients(cur)));

%% --------------------------------------------------------------- colours
bg   = [0.05 0.07 0.09];
fg   = [0.90 0.94 0.95];
dim  = [0.55 0.63 0.66];
grn  = [0.20 1.00 0.40];
btn  = [0.16 0.21 0.25];
cold = struct('high', [0.78 0.08 0.08], 'med', [0.93 0.62 0.05], ...
              'low', [0.10 0.50 0.58], 'ok', [0.10 0.42 0.20]);

%% ------------------------------------------------------------------ start
interactive = strcmpi(p.Results.Visible, 'on');
st.selftest = self_test(cfg, 'Interactive', interactive);
st.sup.selftestPassed = st.selftest.critical;

%% --------------------------------------------------------------------- UI
fig = uifigure('Name', 'SCS-ECG Monitor - SIMULATION', ...
    'Position', [50 40 1260 800], 'Color', bg, ...
    'CloseRequestFcn', @(~,~) closeApp());

root = uigridlayout(fig, [4 1]);
root.RowHeight = {38, 64, '1x', 24};
root.RowSpacing = 4;
root.Padding = [6 6 6 6];
root.BackgroundColor = bg;

% --- row 1: title, role login, clock ------------------------------------
top = uigridlayout(root, [1 4]);
top.Layout.Row = 1;
top.ColumnWidth = {'1x', 250, 120, 80};
top.Padding = [2 0 2 0];
top.BackgroundColor = [0.09 0.12 0.15];

titleLbl = uilabel(top, 'Text', ...
    'SCS-ECG   Medical Digital Twin   |   SIMULATION', ...
    'FontColor', fg, 'FontWeight', 'bold', 'FontSize', 14);
titleLbl.Layout.Column = 1;

roleLbl = uilabel(top, 'Text', 'ROLE (simulated login)', 'FontColor', dim, ...
    'HorizontalAlignment', 'right');
roleLbl.Layout.Column = 2;
roleDD = uidropdown(top, ...
    'Items', {'Physician','Nurse','Rescue','Patient'}, ...
    'Value', 'Physician', 'ValueChangedFcn', @(s,~) applyRole(lower(s.Value)));
roleDD.Layout.Column = 3;

clockLbl = uilabel(top, 'Text', '--:--:--', 'FontColor', dim, ...
    'HorizontalAlignment', 'right');
clockLbl.Layout.Column = 4;

if p.Results.LockRole
    roleLbl.Visible = 'off';
    roleDD.Visible  = 'off';
end

% --- row 2: alarm banner (FR-09, SR-08) ---------------------------------
bannerLbl = uilabel(root, 'Text', '', 'HorizontalAlignment', 'center', ...
    'FontWeight', 'bold', 'FontSize', 20, 'FontColor', [1 1 1], ...
    'BackgroundColor', cold.ok);
bannerLbl.Layout.Row = 2;

% --- row 3: patient list | monitor | panel ------------------------------
body = uigridlayout(root, [1 3]);
body.Layout.Row = 3;
body.ColumnWidth = {250, '1x', 340};
body.ColumnSpacing = 6;
body.Padding = [0 0 0 0];
body.BackgroundColor = bg;

% patient list (physician)
patPnl = uipanel(body, 'Title', 'Patients', 'BackgroundColor', [0.09 0.12 0.15], ...
    'ForegroundColor', fg, 'FontWeight', 'bold', 'FontSize', 12);
patPnl.Layout.Column = 1;
patGrid = uigridlayout(patPnl, [3 1]);
patGrid.RowHeight = {'1x', 96, 40};
patGrid.Padding = [6 4 6 6];
patGrid.BackgroundColor = [0.09 0.12 0.15];

patList = uilistbox(patGrid, 'Items', items, ...
    'Value', items{1}, ...
    'FontSize', 12, 'ValueChangedFcn', @(s,~) onSelect(s.Value));

dsLbl = uilabel(patGrid, 'Text', '', 'FontColor', [0.75 0.82 0.85], ...
    'FontSize', 11, 'WordWrap', 'on', 'VerticalAlignment', 'top');
noteLbl = uilabel(patGrid, 'Text', '', 'FontColor', dim, 'FontSize', 11, ...
    'WordWrap', 'on');

% monitor column
mon = uigridlayout(body, [4 1]);
mon.Layout.Column = 2;
mon.RowHeight = {96, '1x', 44, 44};
mon.RowSpacing = 4;
mon.Padding = [0 0 0 0];
mon.BackgroundColor = bg;

vit = uigridlayout(mon, [1 5]);
vit.Layout.Row = 1;
vit.ColumnWidth = {190, 52, '1x', 110};
vit.Padding = [0 0 0 0];
vit.BackgroundColor = bg;

hrLbl = uilabel(vit, 'Text', '---', 'FontSize', 58, 'FontWeight', 'bold', ...
    'FontColor', grn, 'HorizontalAlignment', 'right');
hrLbl.Layout.Column = 1;
bpmLbl = uilabel(vit, 'Text', 'bpm', 'FontColor', dim, 'FontSize', 15);
bpmLbl.Layout.Column = 2;

rhyBox = uigridlayout(vit, [3 1]);
rhyBox.Layout.Column = 3;
rhyBox.Padding = [6 2 0 2];
rhyBox.RowHeight = {30, 22, 20};
rhyBox.BackgroundColor = bg;
rhythmLbl = uilabel(rhyBox, 'Text', 'rhythm: --', 'FontColor', fg, ...
    'FontSize', 19, 'FontWeight', 'bold');
rhythmLbl.Layout.Row = 1;
qualityLbl = uilabel(rhyBox, 'Text', 'signal: --', 'FontColor', dim, ...
    'FontSize', 13);
qualityLbl.Layout.Row = 2;
advLbl = uilabel(rhyBox, 'Text', '', 'FontColor', [0.75 0.72 0.45], ...
    'FontSize', 12);
advLbl.Layout.Row = 3;

leadLbl = uilabel(vit, 'Text', 'LEAD --', 'FontColor', dim, ...
    'FontSize', 14, 'FontWeight', 'bold', 'HorizontalAlignment', 'right');
leadLbl.Layout.Column = 4;

ax = uiaxes(mon);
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
gridH = gobjects(1, 2);   % two polylines: minor and major grid
traceH = plot(ax, nan, nan, '-', 'LineWidth', 1.3, 'Color', grn);

hist = uigridlayout(mon, [1 4]);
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

act = uigridlayout(mon, [1 4]);
act.Layout.Row = 4;
act.ColumnWidth = {150, 150, 150, '1x'};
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
exportBtn = uibutton(act, 'Text', 'Export log (CSV)', 'BackgroundColor', btn, ...
    'FontColor', fg, 'FontWeight', 'bold', 'ButtonPushedFcn', @(~,~) exportLog());
exportBtn.Layout.Column = 3;
alarmCountLbl = uilabel(act, 'Text', '', 'FontColor', dim, 'FontSize', 12);
alarmCountLbl.Layout.Column = 4;

% right column: self-test, settings, event log
right = uigridlayout(body, [3 1]);
right.Layout.Column = 3;
right.RowHeight = {56, 250, '1x'};
right.RowSpacing = 6;
right.Padding = [0 0 0 0];
right.BackgroundColor = bg;

selfLbl = uilabel(right, 'Text', '', 'FontColor', fg, 'FontSize', 12, ...
    'WordWrap', 'on', 'BackgroundColor', [0.09 0.12 0.15], ...
    'VerticalAlignment', 'center');
selfLbl.Layout.Row = 1;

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

evtPnl = uipanel(right, 'Title', 'Event log', 'BackgroundColor', [0.09 0.12 0.15], ...
    'ForegroundColor', fg, 'FontWeight', 'bold', 'FontSize', 12);
evtPnl.Layout.Row = 3;
evtGrid = uigridlayout(evtPnl, [1 1]);
evtGrid.Padding = [6 4 6 6];
evtGrid.BackgroundColor = [0.09 0.12 0.15];
evtTable = uitable(evtGrid, 'ColumnName', {'Time','Event','Cause','P','Who'}, ...
    'RowName', {}, 'ColumnWidth', {52, 58, 122, 20, 46}, 'FontSize', 11, ...
    'Data', cell(0, 5));

% --- row 4: simulation footer (SR-10) -----------------------------------
footerLbl = uilabel(root, 'Text', ...
    ['SIMULATION - NOT FOR CLINICAL USE. PTB-XL recordings (CC BY 4.0) and ' ...
     'two simulated arrhythmias. Not a medical device.'], ...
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
renderPatient();
tick();
st = session_arm(st);

if p.Results.AutoStart
    tmr = timer('ExecutionMode', 'fixedRate', 'Period', cfg.tick_s, ...
        'BusyMode', 'drop', 'Name', 'ecg_monitor', ...
        'TimerFcn', @(~,~) safeTick());
    start(tmr);
end

app = struct('fig', fig, 'tick', @tick, 'setRole', @applyRole, ...
    'selectPatient', @selectPatientByKey, 'toggleFreeze', @toggleFreeze, ...
    'scrollTo', @scrollTo, 'acknowledge', @doAck, 'silence', @doSilence, ...
    'getState', @getState, 'close', @closeApp, ...
    'h', struct('banner', bannerLbl, 'footer', footerLbl, 'ax', ax, ...
                'trace', traceH, 'table', evtTable, 'roleDD', roleDD, ...
                'list', patList));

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
                advLbl.Text = 'advisory: n/a (no trained model)';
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
            ax.Title.String = '';
        end

        renderBanner(f);

        ackBtn.Enable = onoff(pol.canAcknowledge && f.active && ~st.alarm.acknowledged);
        silBtn.Enable = onoff(pol.canSilence && f.active && f.audible);

        if isempty(f.alarms)
            alarmCountLbl.Text = '';
        elseif numel(f.alarms) == 1
            alarmCountLbl.Text = '1 active alarm';
        else
            alarmCountLbl.Text = sprintf('%d active alarms', numel(f.alarms));
        end

        freezeBtn.Text = ternary(f.frozen, 'Resume live', 'Freeze');
        histLbl.Text = ternary(f.frozen, ...
            sprintf('%.0f s back - alarms still running', f.scrollBack + dispS), '');

        speedLbl.Text = sprintf('%g mm/s    %g mm/mV', ...
            st.cfg.sweep_speed, st.cfg.gain);

        clockLbl.Text = char(datetime('now', 'Format', 'HH:mm:ss'));

        if f.nLog ~= lastNLog
            lastNLog = f.nLog;
            rows = event_log_table(f.log);
            if size(rows, 1) > 40, rows = rows(1:40, :); end
            evtTable.Data = rows;
        end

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
        if f.suppressed, txt = "UNRELIABLE"; end
    end

    function t = axes_title(dispS, f)
        if f.frozen
            t = sprintf('FROZEN  -  %.0f s before now', f.scrollBack + dispS);
        elseif f.quality == "NO_SIGNAL"
            t = 'NO SIGNAL';
        elseif f.quality == "LEAD_OFF"
            t = 'LEAD OFF  -  check electrodes';
        elseif st.patient.source == "ptbxl"
            t = sprintf('LIVE  -  Lead %s  -  record %d loop  -  %d s', ...
                upper(st.patient.lead), st.patient.ecg_id, round(dispS));
        else
            t = sprintf('LIVE  -  Lead %s  -  simulated  -  %d s', ...
                upper(st.patient.lead), round(dispS));
        end
    end

    function renderBanner(f)
        if ~pol.showAlarmDetail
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
        if dataNote ~= ""
            txt = txt + "   |   " + dataNote;
            selfLbl.FontColor = [1 0.75 0.4];
        end
        selfLbl.Text = txt;
    end

    function renderPatient()
        e = patients(cur);
        if pol.canSeeDataset
            dsLbl.Text = sprintf('Dataset: %s\nRecord %s\nAnalysis lead %s', ...
                e.dataset, record_name(e), upper(e.lead));
            noteLbl.Text = e.note;
        else
            dsLbl.Text = '';
            noteLbl.Text = '';
        end
    end

    % --------------------------------------------------------------- input
    function onSelect(value)
        k = find(strcmp(items, value), 1);
        if ~isempty(k), selectPatient(k); end
    end

    function selectPatient(k)
        if ~pol.canNavigate || k == cur, return; end
        cur = k;
        st = session_patient(st, patients(cur));
        st = session_record(st, patients(cur).s, record_name(patients(cur)));
        st = session_arm(st);
        patList.Value = items{cur};
        renderPatient();
        tick();
    end

    function selectPatientByKey(key)
        k = find(string({patients.key}) == string(key), 1);
        if ~isempty(k), selectPatient(k); end
    end

    function applyRole(name)
        st = session_role(st, name);
        pol = access_policy(name);
        roleDD.Value = [upper(pol.role(1)) pol.role(2:end)];

        ackBtn.Visible = onoff(pol.canAcknowledge);
        silBtn.Visible = onoff(pol.canSilence);
        alarmCountLbl.Visible = onoff(pol.showAlarmDetail);
        freezeBtn.Visible = onoff(pol.showFreeze);
        hist.Visible = onoff(pol.showFreeze);
        exportBtn.Visible = onoff(pol.canExport);
        patPnl.Visible = onoff(pol.canNavigate);
        setPnl.Visible = onoff(pol.canConfigureLimits || pol.canConfigureDisplay);
        evtPnl.Visible = onoff(pol.showEvents);
        body.ColumnWidth = {rowsize(pol.canNavigate, 250), '1x', ...
            rowsize(pol.showEvents || setPnl.Visible, 340)};

        lowSp.Enable = onoff(pol.canConfigureLimits);
        highSp.Enable = onoff(pol.canConfigureLimits);
        silSp.Enable = onoff(pol.canConfigureLimits);
        sweepDD.Enable = onoff(pol.canConfigureDisplay);
        gainDD.Enable = onoff(pol.canConfigureDisplay);

        rhyBox.Visible = onoff(pol.showRhythm);
        qualityLbl.Visible = onoff(pol.showRhythm);
        advLbl.Visible = onoff(pol.showRhythm);
        leadLbl.Visible = onoff(pol.showGrid);
        if pol.showGrid
            leadLbl.Text = "LEAD " + upper(st.patient.lead);
        end
        histLbl.Visible = onoff(pol.showFreeze);
        speedLbl.Visible = onoff(pol.showGrid);
        hrLbl.FontSize = pol.hrFont;
        bannerLbl.FontSize = pol.bannerFont;

        renderPatient();
        redrawGrid();
        if ~pol.showGrid
            ax.XTick = []; ax.YTick = [];
            ax.XColor = backgroundColor(); ax.YColor = backgroundColor();
            ax.Title.String = '';
        end
        if ~isempty(curF), applyFrame(curF); end
    end

    function redrawGrid()
        % Two polyline objects instead of one line per millimetre: the grid
        % is static, and 150 graphics objects cost more to repaint than the
        % trace they sit behind.
        d    = display_seconds(st.cfg);
        xMin = 1 / st.cfg.sweep_speed;
        yMin = 1 / st.cfg.gain;
        yl   = [-1.0 1.5] * 10 / st.cfg.gain;

        [xm, ym, xM, yM] = grid_arrays(d, xMin, yMin, yl);
        delete(gridH(isvalid(gridH)));
        gridH(1) = plot(ax, xm, ym, '-', 'Color', [0.10 0.20 0.16]);
        gridH(2) = plot(ax, xM, yM, '-', 'Color', [0.20 0.36 0.28]);
        uistack(traceH, 'top');

        ax.XLim = [0 d];
        ax.YLim = yl;
        ax.XTick = 0:5*xMin:d;
        ax.YTick = -1:0.5:1.5;
    end

    function changeSetting(name, value)
        [st, ok, msg] = session_setting(st, name, value);
        if ~ok
            selfLbl.Text = "CONFIG REJECTED (" + string(name) + "): " + string(msg);
            selfLbl.FontColor = [1 0.45 0.45];
            lowSp.Value  = st.cfg.hr_low;
            highSp.Value = st.cfg.hr_high;
            silSp.Value  = st.cfg.silence_time;
            sweepDD.Value = num2str(st.cfg.sweep_speed);
            gainDD.Value  = num2str(st.cfg.gain);
            return;
        end
        renderSelfTest();
        redrawGrid();
    end

    function doAck()
        if ~pol.canAcknowledge, return; end
        st = session_ack(st);
        tick();
    end

    function doSilence()
        if ~pol.canSilence, return; end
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
        if ~pol.canExport, return; end
        [file, path] = uiputfile('*.csv', 'Export event log', 'ecg_event_log.csv');
        if isequal(file, 0), return; end
        event_log_export(st.log, fullfile(path, file));
        selfLbl.Text = sprintf('Event log exported: %d records', numel(st.log));
        selfLbl.FontColor = [0.55 0.95 0.65];
    end

    % --------------------------------------------------------------- misc
    function s = getState()
        s = struct('role', st.role, 'patientKey', st.patient.key, ...
            'patientLabel', st.patient.label, 'patientDataset', st.patient.dataset, ...
            'patientSource', st.patient.source, 'patientRecord', st.patient.ecg_id, ...
            'patientLead', st.patient.lead, ...
            'frozen', st.freeze, 'hr', st.hr, 'quality', st.quality, ...
            'alarmActive', st.alarm.active, 'alarmCause', st.alarm.cause, ...
            'alarmText', st.alarm.text, 'alarmAudible', st.alarm.audible, ...
            'alarmPriority', st.alarm.priority, 'nAlarms', numel(st.alarm.alarms), ...
            'nLog', numel(st.log), 'stallCount', st.sup.stallCount, ...
            'bannerText', bannerLbl.Text, 'footerText', footerLbl.Text, ...
            't', st.t, 'selftest', st.selftest, 'alarm', st.alarm);
    end

    function closeApp()
        if ~isempty(tmr) && isvalid(tmr), stop(tmr); delete(tmr); end
        alarm_audio_stop(st.cfg);
        if isvalid(fig), delete(fig); end
    end
end

%% ============================================================ local helpers
function [patients, note] = load_patients(cfg)
%LOAD_PATIENTS The demonstration set, or a clear fallback if it is not local.
note = "";
try
    patients = demo_signals(cfg);
catch err
    note = "PTB-XL not cached - run demo_fetch (see data/README.md)";
    warning('ecg_monitor:noData', '%s', err.message);
    [s, ~] = generate_ecg(10, 75, "normal", cfg);
    patients = struct('key', "normal", 'label', "synthetic fallback", ...
        'dataset', "none", 'expects', "none", 'note', string(note), ...
        'source', "sim", 'ecg_id', NaN, 's', s);
end
end

% ----------------------------------------------------------------------
function items = patient_items(P)
items = cell(1, numel(P));
for k = 1:numel(P)
    if P(k).source == "ptbxl"
        items{k} = sprintf('%s   (#%d)', P(k).label, P(k).ecg_id);
    else
        items{k} = sprintf('%s   [simulated]', P(k).label);
    end
end
end

% ----------------------------------------------------------------------
function name = record_name(e)
if e.source == "ptbxl"
    name = "ptbxl:" + string(e.ecg_id);
else
    name = "sim:" + string(e.key);
end
end

% ----------------------------------------------------------------------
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

% ----------------------------------------------------------------------
function [xm, ym, xM, yM] = grid_arrays(d, xMin, yMin, yl)
% Two polylines with NaN separators: minor (1 mm) and major (5 mm) grid.
xm = zeros(1, 0); ym = zeros(1, 0);
xM = zeros(1, 0); yM = zeros(1, 0);

x = 0;
while x <= d + eps
    if is_major(x, 5*xMin)
        xM = [xM, x, x, NaN]; yM = [yM, yl(1), yl(2), NaN]; %#ok<AGROW>
    else
        xm = [xm, x, x, NaN]; ym = [ym, yl(1), yl(2), NaN]; %#ok<AGROW>
    end
    x = x + xMin;
end
y = ceil(yl(1)/yMin)*yMin;
while y <= yl(2) + eps
    if is_major(y, 5*yMin)
        xM = [xM, 0, d, NaN]; yM = [yM, y, y, NaN]; %#ok<AGROW>
    else
        xm = [xm, 0, d, NaN]; ym = [ym, y, y, NaN]; %#ok<AGROW>
    end
    y = y + yMin;
end
end
