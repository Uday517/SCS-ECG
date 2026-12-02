function app = role_monitor(varargin)
%ROLE_MONITOR  Role-based, animated bedside monitor (SIMULATION).
%   app = ROLE_MONITOR()                    physician view
%   app = ROLE_MONITOR('Role','patient')
%
%   Name-value options
%     'Role'      physician | nurse | paramedic | patient | relative
%     'Visible'   'on' (default) | 'off'   ('off' is used by the tests)
%     'AutoStart' true (default) | false   start the animation timer
%     'LockRole'  false (default) | true   hide the role selector
%     'Source'    function handle  x = f(n, scenario)  returning n samples
%                 [mV] at cfg.fs. Default: built-in synthetic generator.
%
%   Spec traceability
%     section 9  five role views, role selector
%     FR-15      freeze + scroll back through the last 5 minutes
%     SR-08      patient / relative: no controls, no alarm details
%     SR-10      status banner and simulation footer in EVERY view
%
%   Returned struct 'app' exposes tick(), setRole(), setScenario(),
%   toggleFreeze(), scrollTo(), acknowledge(), getState(), close(), h.
%
%   NOTE: demo alarm logic and thresholds below are placeholders. They must
%   be replaced by src/alarm (rhythm rules + alarm state machine) and
%   src/config/config.m (NFR-05: every threshold lives in config.m).

p = inputParser;
addParameter(p, 'Role', 'physician');
addParameter(p, 'Visible', 'on');
addParameter(p, 'AutoStart', true);
addParameter(p, 'LockRole', false);
addParameter(p, 'Source', []);
parse(p, varargin{:});

%% ------------------------------------------------------------------ config
% TODO(NFR-05): move to src/config/config.m
cfg = struct( ...
    'fs',          250, ...     % Hz
    'windowSec',   8, ...       % visible sweep width
    'historySec',  300, ...     % FR-15: last 5 minutes
    'tickSec',     0.04, ...    % animation step (25 frames/s)
    'gapSec',      0.35, ...    % erase gap ahead of the sweep cursor
    'asystoleSec', 4, ...
    'tachyBpm',    120, ...
    'bradyBpm',    45, ...
    'silenceSec',  120, ...
    'rThreshMv',   0.45, ...
    'refracSec',   0.25, ...
    'yLim',        [-0.7 1.4]);

%% ------------------------------------------------------------------- state
nW   = round(cfg.windowSec * cfg.fs);
nGap = round(cfg.gapSec * cfg.fs);
cap  = round((cfg.historySec + cfg.windowSec + 5) * cfg.fs);
buf  = zeros(cap, 1);        % ring buffer, newest sample = sample number cnt
cnt  = 0;                    % samples written so far
simT = 0;                    % simulated time [s]

scenario = 'normal';
srcFcn = p.Results.Source;
if isempty(srcFcn), srcFcn = @demoSource; end
ds = struct('hr', 72, 'phase', 0, 't', 0);       % demo generator state

swX = (0:nW-1)' / cfg.fs;    % sweep display
swY = nan(nW, 1);
swPos = 0;

frozen = false;
freezeCnt = 0;

prevSample = 0; lastBeatT = 0; beatTimes = []; hr = NaN; pulseT = -10;
alarm = struct('active', false, 'cause', '', 'prio', '', 'acked', false);
silencedUntil = 0;
evtRows = cell(0, 4);
bannerKey = '';
lastHrTxt = '';
lastRhythmTxt = '';
roleName = 'physician';
pol = role_policy(roleName);
tmr = [];

%% ---------------------------------------------------------------------- UI
bg  = [0.06 0.08 0.10];
fg  = [0.92 0.95 0.96];
grn = [0.25 1.00 0.45];
btn = [0.18 0.23 0.28];

fig = uifigure('Name', 'SCS-ECG Role Monitor (SIMULATION)', ...
    'Position', [100 100 1000 600], 'Color', bg, ...
    'Visible', p.Results.Visible, 'CloseRequestFcn', @(~,~) closeApp());

rootGrid = uigridlayout(fig, [4 1]);
rootGrid.RowHeight = {30, 46, '1x', 24};
rootGrid.Padding = [0 0 0 0];
rootGrid.RowSpacing = 0;
rootGrid.BackgroundColor = bg;

% --- row 1: simulation harness bar (role selector lives here) -------------
topGrid = uigridlayout(rootGrid, [1 3]);
topGrid.Layout.Row = 1;
topGrid.ColumnWidth = {'1x', 90, 130};
topGrid.Padding = [6 2 6 2];
topGrid.BackgroundColor = [0.10 0.13 0.16];
titleLbl = uilabel(topGrid, 'Text', 'SCS-ECG  |  Medical Digital Twin  |  SIMULATION', ...
    'FontColor', fg, 'FontWeight', 'bold');
titleLbl.Layout.Column = 1;
roleLbl = uilabel(topGrid, 'Text', 'Role (sim.):', 'FontColor', fg, ...
    'HorizontalAlignment', 'right');
roleLbl.Layout.Column = 2;
roleDD = uidropdown(topGrid, 'Items', {'Physician','Nurse','Paramedic','Patient','Relative'}, ...
    'Value', 'Physician', 'ValueChangedFcn', @(s,~) applyRole(lower(s.Value)));
roleDD.Layout.Column = 3;
if p.Results.LockRole
    roleLbl.Visible = 'off';
    roleDD.Visible = 'off';
end

% --- row 2: status banner (SR-10) ------------------------------------------
bannerLbl = uilabel(rootGrid, 'Text', '', 'HorizontalAlignment', 'center', ...
    'FontWeight', 'bold', 'FontSize', 18, 'FontColor', [1 1 1], ...
    'BackgroundColor', [0.12 0.45 0.22]);
bannerLbl.Layout.Row = 2;

% --- row 3: body ------------------------------------------------------------
bodyGrid = uigridlayout(rootGrid, [1 2]);
bodyGrid.Layout.Row = 3;
bodyGrid.ColumnWidth = {'1x', 280};
bodyGrid.Padding = [4 4 4 4];
bodyGrid.ColumnSpacing = 6;
bodyGrid.BackgroundColor = bg;

leftGrid = uigridlayout(bodyGrid, [5 1]);
leftGrid.Layout.Column = 1;
leftGrid.RowHeight = {64, '1x', 40, 40, 40};
leftGrid.Padding = [0 0 0 0];
leftGrid.RowSpacing = 4;
leftGrid.BackgroundColor = bg;

% vitals strip
vitGrid = uigridlayout(leftGrid, [1 4]);
vitGrid.Layout.Row = 1;
vitGrid.ColumnWidth = {70, 190, 60, '1x'};
vitGrid.Padding = [0 0 0 0];
vitGrid.BackgroundColor = bg;
heartLbl = uilabel(vitGrid, 'Text', char(9829), 'FontSize', 30, ...
    'FontColor', [0.35 0.10 0.10], 'HorizontalAlignment', 'center');
heartLbl.Layout.Column = 1;
hrLbl = uilabel(vitGrid, 'Text', '--', 'FontSize', 40, 'FontWeight', 'bold', ...
    'FontColor', grn, 'HorizontalAlignment', 'right');
hrLbl.Layout.Column = 2;
bpmLbl = uilabel(vitGrid, 'Text', 'bpm', 'FontColor', [0.6 0.7 0.65], ...
    'FontSize', 14);
bpmLbl.Layout.Column = 3;
rhythmLbl = uilabel(vitGrid, 'Text', '', 'FontColor', fg, 'FontSize', 18, ...
    'FontWeight', 'bold');
rhythmLbl.Layout.Column = 4;

% ECG axes
ax = uiaxes(leftGrid);
ax.Layout.Row = 2;
ax.Toolbar.Visible = 'off';
try disableDefaultInteractivity(ax); catch, end %#ok<NOCOM>
hold(ax, 'on');
hTrace = plot(ax, swX, swY, '-', 'LineWidth', 1.6, 'Color', grn);
hDot   = plot(ax, NaN, NaN, 'o', 'MarkerSize', 7, 'MarkerFaceColor', [1 1 1], ...
    'MarkerEdgeColor', [1 1 1]);
ax.Box = 'on';

% history strip (FR-15)
histGrid = uigridlayout(leftGrid, [1 3]);
histGrid.Layout.Row = 3;
histGrid.ColumnWidth = {120, '1x', 190};
histGrid.Padding = [0 0 0 0];
histGrid.BackgroundColor = bg;
freezeBtn = uibutton(histGrid, 'Text', 'Freeze', 'BackgroundColor', btn, ...
    'FontColor', fg, 'FontWeight', 'bold', 'ButtonPushedFcn', @(~,~) toggleFreeze());
freezeBtn.Layout.Column = 1;
slider = uislider(histGrid, 'Limits', [-1 0], 'Value', 0, ...
    'MajorTicks', [], 'MinorTicks', [], ...
    'ValueChangingFcn', @(~,e) scrollTo(-e.Value), ...
    'ValueChangedFcn',  @(s,~) scrollTo(-s.Value));
slider.Layout.Column = 2;
histLbl = uilabel(histGrid, 'Text', '', 'FontColor', fg);
histLbl.Layout.Column = 3;

% action strip
actGrid = uigridlayout(leftGrid, [1 3]);
actGrid.Layout.Row = 4;
actGrid.ColumnWidth = {150, 150, '1x'};
actGrid.Padding = [0 0 0 0];
actGrid.BackgroundColor = bg;
ackBtn = uibutton(actGrid, 'Text', 'Acknowledge', 'BackgroundColor', btn, ...
    'FontColor', fg, 'FontWeight', 'bold', 'Enable', 'off', ...
    'ButtonPushedFcn', @(~,~) onAck());
ackBtn.Layout.Column = 1;
silBtn = uibutton(actGrid, 'Text', 'Silence', 'BackgroundColor', btn, ...
    'FontColor', fg, 'FontWeight', 'bold', 'Enable', 'off', ...
    'ButtonPushedFcn', @(~,~) onSilence());
silBtn.Layout.Column = 2;

% scenario strip (simulation inputs)
scnGrid = uigridlayout(leftGrid, [1 5]);
scnGrid.Layout.Row = 5;
scnGrid.Padding = [0 0 0 0];
scnGrid.BackgroundColor = bg;
scnNames = {'Normal','Tachy','Brady','Asystole','VF'};
scnKeys  = {'normal','tachy','brady','asystole','vf'};
for i = 1:5
    b = uibutton(scnGrid, 'Text', scnNames{i}, 'BackgroundColor', btn, ...
        'FontColor', fg, 'ButtonPushedFcn', @(~,~) setScenario(scnKeys{i})); %#ok<NASGU>
end

% event list panel (physician / nurse)
evtPanel = uipanel(bodyGrid, 'Title', 'Event log', 'BackgroundColor', bg, ...
    'ForegroundColor', fg);
evtPanel.Layout.Column = 2;
evtGrid = uigridlayout(evtPanel, [1 1]);
evtGrid.Padding = [2 2 2 2];
evtGrid.BackgroundColor = bg;
evtTable = uitable(evtGrid, 'ColumnName', {'Time','Event','Cause','Prio'}, ...
    'RowName', {}, 'ColumnWidth', {48, 62, 'auto', 42}, 'FontSize', 11, ...
    'BackgroundColor', [0.12 0.15 0.18; 0.16 0.20 0.24], 'ForegroundColor', fg, ...
    'Data', cell(0, 4));

% --- row 4: simulation footer (SR-10) --------------------------------------
footerLbl = uilabel(rootGrid, ...
    'Text', 'SIMULATION - synthetic / recorded data only. Not a medical device. Not for diagnosis or patient care.', ...
    'HorizontalAlignment', 'center', 'FontColor', [1 0.85 0.4], ...
    'BackgroundColor', [0.15 0.12 0.04], 'FontWeight', 'bold');
footerLbl.Layout.Row = 4;

%% --------------------------------------------------------------- start up
applyRole(p.Results.Role);

if p.Results.AutoStart
    tmr = timer('ExecutionMode', 'fixedRate', 'Period', cfg.tickSec, ...
        'BusyMode', 'drop', 'Name', 'role_monitor', ...
        'TimerFcn', @(~,~) safeTick());
    start(tmr);
end

hs = struct('banner', bannerLbl, 'footer', footerLbl, 'body', bodyGrid, ...
    'roleDD', roleDD, 'slider', slider, 'evtPanel', evtPanel, ...
    'rhythmLbl', rhythmLbl, 'hrLbl', hrLbl, 'ax', ax, 'trace', hTrace);
app = struct('fig', fig, 'tick', @tick, 'setRole', @applyRole, ...
    'setScenario', @setScenario, 'toggleFreeze', @toggleFreeze, ...
    'scrollTo', @scrollTo, 'acknowledge', @onAck, 'getState', @getState, ...
    'close', @closeApp, 'h', hs);

%% ===================================================== nested functions ===
    function applyRole(name)
        roleName = lower(char(name));
        pol = role_policy(roleName);
        roleDD.Value = [upper(roleName(1)) roleName(2:end)];
        if frozen && ~pol.showFreeze, setFrozen(false); end

        leftGrid.RowHeight = {pol.vitalsH, '1x', rowSize(pol.showFreeze, 40), ...
            rowSize(pol.showAck, 40), rowSize(pol.showScenario, 40)};
        bodyGrid.ColumnWidth = {'1x', rowSize(pol.showEvents, 280)};

        histGrid.Visible  = onoff(pol.showFreeze);
        slider.Visible    = onoff(pol.showScroll);
        actGrid.Visible   = onoff(pol.showAck);
        scnGrid.Visible   = onoff(pol.showScenario);
        evtPanel.Visible  = onoff(pol.showEvents);
        rhythmLbl.Visible = onoff(pol.showRhythm);

        hrLbl.FontSize = pol.hrFont;
        bannerLbl.FontSize = pol.bannerFont;
        styleAxes();
        bannerKey = '';
        lastHrTxt = ''; lastRhythmTxt = '';
        renderBanner();
        updateVitals();
    end

    function styleAxes()
        ax.Color = [0.02 0.03 0.04];
        ax.XLim = [0 cfg.windowSec];
        ax.YLim = cfg.yLim;
        if pol.showGrid
            ax.XGrid = 'on'; ax.YGrid = 'on';
            ax.GridColor = [0.35 0.5 0.4]; ax.GridAlpha = 0.35;
            ax.XTick = 0:1:cfg.windowSec; ax.YTick = -0.5:0.5:1;
            ax.XColor = [0.7 0.8 0.75]; ax.YColor = [0.7 0.8 0.75];
            ax.YLabel.String = 'mV'; ax.YLabel.Color = [0.7 0.8 0.75];
        else
            ax.XGrid = 'off'; ax.YGrid = 'off';
            ax.XTick = []; ax.YTick = [];
            ax.XColor = [0.2 0.3 0.25]; ax.YColor = [0.2 0.3 0.25];
            ax.YLabel.String = '';
        end
        updateTitle();
    end

    function updateTitle()
        if ~pol.showGrid
            ax.Title.String = '';
        elseif frozen
            ax.Title.String = 'FROZEN - Lead II (simulated)';
            ax.Title.Color = [1 0.8 0.3];
        else
            ax.Title.String = 'LIVE - Lead II (simulated)';
            ax.Title.Color = [0.7 0.8 0.75];
        end
    end

    % ---------------------------------------------------------- acquisition
    function tick()
        if ~isvalid(fig), return; end
        n = round(cfg.fs * cfg.tickSec);
        x = srcFcn(n, scenario);
        x = x(:);
        t0 = cnt;
        buf(mod(cnt + (0:numel(x)-1), cap) + 1) = x;
        cnt = cnt + numel(x);
        simT = cnt / cfg.fs;
        detectBeats(x, t0);
        updateAlarm();
        if ~frozen, drawLive(x); end
        updateVitals();
        renderBanner();
        if ~isempty(tmr) && isvalid(tmr), drawnow limitrate; end
    end

    function safeTick()
        try
            tick();
        catch ME
            if ~isempty(tmr) && isvalid(tmr), stop(tmr); end
            warning('role_monitor:tick', '%s', ME.message);
        end
    end

    function x = demoSource(n, scen)
        % Synthetic ECG: P-QRS-T per beat; smooth HR transitions.
        dt = 1 / cfg.fs;
        switch scen
            case 'tachy', tgt = 145;
            case 'brady', tgt = 38;
            otherwise,    tgt = 72;
        end
        ds.hr = ds.hr + 0.08 * (tgt - ds.hr);
        switch scen
            case 'asystole'
                x = 0.01 * randn(n, 1);
            case 'vf'
                t = ds.t + (0:n-1)' * dt;
                x = 0.14 * sin(2*pi*4.6*t + 1.5*sin(2*pi*0.4*t)) ...
                  + 0.09 * sin(2*pi*7.1*t) + 0.02 * randn(n, 1);
            otherwise
                T = 60 / ds.hr;
                ph = ds.phase + (1:n)' * dt / T;
                ds.phase = mod(ph(end), 1);
                ph = mod(ph, 1);
                g = @(c, a, s) a * exp(-((ph - c).^2) / (2 * s^2));
                x = g(0.12, 0.12, 0.030) + g(0.190, -0.12, 0.012) ...
                  + g(0.210, 1.00, 0.014) + g(0.232, -0.22, 0.012) ...
                  + g(0.420, 0.30, 0.050) + 0.01 * randn(n, 1);
        end
        ds.t = ds.t + n * dt;
    end

    function detectBeats(x, t0)
        % simple adaptive threshold R detector (placeholder for src/processing)
        thr = max(cfg.rThreshMv, 0.6 * max(getSeg(cnt, 3 * cfg.fs)));
        for k = 1:numel(x)
            tk = (t0 + k) / cfg.fs;
            if x(k) >= thr && prevSample < thr && (tk - lastBeatT) > cfg.refracSec
                lastBeatT = tk;
                pulseT = tk;
                beatTimes = [beatTimes tk]; %#ok<AGROW>
                beatTimes = beatTimes(max(1, end-5):end);
                if numel(beatTimes) >= 2
                    d = diff(beatTimes);
                    hr = 60 / mean(d(max(1, end-2):end));
                end
            end
            prevSample = x(k);
        end
        if simT - lastBeatT > 6
            hr = NaN; beatTimes = [];
        end
    end

    % ------------------------------------------------------------- alarms
    function updateAlarm()
        % placeholder rules (replace by src/alarm)
        cause = ''; prio = '';
        if strcmp(scenario, 'vf')
            cause = 'VENTRICULAR FIBRILLATION'; prio = 'HIGH';
        elseif simT - lastBeatT > cfg.asystoleSec
            cause = 'ASYSTOLE'; prio = 'HIGH';
        elseif ~isnan(hr) && hr > cfg.tachyBpm
            cause = 'TACHYCARDIA'; prio = 'MED';
        elseif ~isnan(hr) && hr < cfg.bradyBpm
            cause = 'BRADYCARDIA'; prio = 'MED';
        end
        if ~isempty(cause)
            if ~alarm.active || ~strcmp(alarm.cause, cause)
                alarm = struct('active', true, 'cause', cause, 'prio', prio, 'acked', false);
                silencedUntil = 0;
                logEvent('ALARM', cause, prio);
            end
        elseif alarm.active
            logEvent('CLEAR', alarm.cause, alarm.prio);
            alarm = struct('active', false, 'cause', '', 'prio', '', 'acked', false);
            silencedUntil = 0;
        end
    end

    function onAck()
        if alarm.active && ~alarm.acked
            alarm.acked = true;
            logEvent('ACK', alarm.cause, alarm.prio);
            renderBanner();
        end
    end

    function onSilence()
        if alarm.active
            silencedUntil = simT + cfg.silenceSec;
            logEvent('SILENCE', alarm.cause, alarm.prio);
            renderBanner();
        end
    end

    function setScenario(s)
        scenario = s;
        logEvent('SIM', s, '-');
    end

    function logEvent(kind, cause, prio)
        evtRows(end+1, :) = {fmtT(simT), kind, cause, prio};
        evtTable.Data = evtRows(end:-1:1, :);   % newest first
    end

    % ------------------------------------------------------------ drawing
    function drawLive(x)
        n = numel(x);
        idx = mod(swPos + (0:n-1), nW) + 1;
        swY(idx) = x;
        swPos = mod(swPos + n, nW);
        swY(mod(swPos + (0:nGap-1), nW) + 1) = NaN;   % erase gap ahead of cursor
        hTrace.YData = swY;
        hDot.XData = swX(idx(end));
        hDot.YData = x(end);
    end

    function resetSweep()
        swY(:) = NaN;
        swPos = 0;
        hTrace.YData = swY;
    end

    function updateVitals()
        if isnan(hr), txt = '--'; else, txt = sprintf('%d', round(hr)); end
        if ~strcmp(txt, lastHrTxt), hrLbl.Text = txt; lastHrTxt = txt; end
        if pol.showRhythm
            if alarm.active, rt = alarm.cause; else, rt = 'Sinus rhythm (simulated)'; end
            if ~strcmp(rt, lastRhythmTxt), rhythmLbl.Text = rt; lastRhythmTxt = rt; end
        end
        k = exp(-(simT - pulseT) / 0.12);             % heart-beat pulse
        heartLbl.FontSize = round(30 + 14 * k);
        heartLbl.FontColor = [0.35 0.10 0.10] + k * [0.65 0.20 0.20];
    end

    function renderBanner()
        if pol.showAlarmDetail
            if ~alarm.active
                txt = 'MONITORING - no active alarm'; col = [0.12 0.45 0.22];
            elseif ~alarm.acked
                fl = mod(floor(simT * 2), 2);          % 1 Hz flash
                txt = sprintf('ALARM [%s]: %s - acknowledge', alarm.prio, alarm.cause);
                col = fl * [0.85 0.10 0.10] + (1 - fl) * [0.50 0.05 0.05];
            else
                txt = sprintf('ACKNOWLEDGED: %s', alarm.cause); col = [0.75 0.50 0.05];
            end
            if alarm.active && simT < silencedUntil
                txt = [txt '   (audio silenced)'];
            end
        else
            % SR-08: no alarm details for patient / relative
            txt = 'Monitoring in progress'; col = [0.15 0.30 0.45];
        end
        key = sprintf('%s|%.2f', txt, col(1));
        if ~strcmp(key, bannerKey)
            bannerKey = key;
            bannerLbl.Text = txt;
            bannerLbl.BackgroundColor = col;
            ackBtn.Enable = onoff(alarm.active && ~alarm.acked);
            silBtn.Enable = onoff(alarm.active && simT >= silencedUntil);
        end
    end

    % ------------------------------------------------- freeze / history (FR-15)
    function toggleFreeze()
        if pol.showFreeze, setFrozen(~frozen); end
    end

    function setFrozen(tf)
        if tf == frozen, return; end
        frozen = tf;
        if frozen
            freezeCnt = cnt;
            maxBack = max(1, min(cfg.historySec - cfg.windowSec, (freezeCnt - nW) / cfg.fs));
            slider.Value = 0;
            slider.Limits = [-maxBack 0];
            slider.Value = 0;
            freezeBtn.Text = 'Resume live';
            hDot.XData = NaN; hDot.YData = NaN;
            scrollTo(0);
        else
            freezeBtn.Text = 'Freeze';
            histLbl.Text = '';
            resetSweep();
            updateTitle();
        end
    end

    function scrollTo(back)
        % back = seconds before the freeze moment at the END of the window
        if ~frozen, return; end
        back = max(0, back);
        hTrace.YData = getSeg(freezeCnt - round(back * cfg.fs), nW);
        histLbl.Text = sprintf('%.0f s ... %.0f s before freeze', back + cfg.windowSec, back);
        updateTitle();
    end

    function seg = getSeg(endCnt, n)
        % n samples ending at absolute sample number endCnt (NaN where unavailable)
        seg = nan(n, 1);
        first = endCnt - n + 1;
        lo = max([first, cnt - cap + 1, 1]);
        if endCnt >= lo
            s = lo:endCnt;
            seg(s - first + 1) = buf(mod(s - 1, cap) + 1);
        end
    end

    % ------------------------------------------------------------- misc
    function st = getState()
        st = struct('role', roleName, 'frozen', frozen, ...
            'alarmActive', alarm.active, 'alarmCause', alarm.cause, ...
            'acked', alarm.acked, 'nEvents', size(evtRows, 1), ...
            'nSamples', cnt, 'bannerText', bannerLbl.Text, ...
            'footerText', footerLbl.Text);
    end

    function closeApp()
        if ~isempty(tmr) && isvalid(tmr), stop(tmr); delete(tmr); end
        if isvalid(fig), delete(fig); end
    end
end

%% ============================================================ local helpers
function s = onoff(tf)
if tf, s = 'on'; else, s = 'off'; end
end

function v = rowSize(tf, v0)
if tf, v = v0; else, v = 0; end
end

function s = fmtT(t)
s = sprintf('%02d:%04.1f', floor(t / 60), mod(t, 60));
end
