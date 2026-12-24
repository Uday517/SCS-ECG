function app = live_monitor()
%LIVE_MONITOR Scrolling ECG monitor (simulation). Timer-driven, 25 Hz.
%   APP = LIVE_MONITOR() opens the monitor window. Close it to stop.
%
%   The figure renders only what SESSION_STEP returns, so the pipeline stays
%   testable without a display (see test_session).
%
%   Simulation only: every screen carries the SR-10 banner.

cfg = config();
st  = session_init(cfg);

fig = uifigure('Name', 'ECG Monitor - SIMULATION', 'Position', [80 80 1020 640]);
fig.CloseRequestFcn = @(~,~) onClose();

% --- alarm banner (top) ------------------------------------------------
banner = uilabel(fig, 'Position', [20 585 980 36], 'FontSize', 16, ...
    'FontWeight', 'bold', 'HorizontalAlignment', 'center', ...
    'Text', 'NO ALARM', 'BackgroundColor', [0.92 0.92 0.92], ...
    'FontColor', [0 0 0]);

% --- waveform ----------------------------------------------------------
ax = uiaxes(fig, 'Position', [20 250 700 310]);
ax.XGrid = 'on'; ax.YGrid = 'on';
ax.YLim  = [-1.0 1.5]; ax.XLim = [0 5];
ax.YLabel.String = 'ECG [mV]'; ax.XLabel.String = 'time [s]';
ax.FontSize = 11;
% Light background: the figure is shown on a projector, not in a dark room.
ax.Color = [1 1 1]; ax.XColor = [0 0 0]; ax.YColor = [0 0 0];
ax.GridColor = [0.65 0.65 0.65]; ax.GridAlpha = 0.4;
lineH = plot(ax, nan, nan, 'Color', [0.05 0.15 0.55], 'LineWidth', 0.9);

% --- numerics ----------------------------------------------------------
uilabel(fig, 'Position', [740 540 240 24], 'Text', 'HEART RATE', 'FontSize', 12);
hrTxt = uilabel(fig, 'Position', [740 455 240 80], 'Text', '--', ...
    'FontSize', 56, 'FontWeight', 'bold');
uilabel(fig, 'Position', [740 430 240 22], 'Text', 'bpm', 'FontSize', 12);
rhyTxt  = uilabel(fig, 'Position', [740 390 250 24], 'Text', 'rhythm: --', 'FontSize', 13);
qualTxt = uilabel(fig, 'Position', [740 364 250 22], 'Text', 'quality: --', 'FontSize', 12);

% --- scenario buttons --------------------------------------------------
uilabel(fig, 'Position', [20 205 200 22], 'Text', 'Scenario', 'FontWeight', 'bold');
mkBtn = @(x, txt, cb) uibutton(fig, 'Position', [x 170 118 28], ...
    'Text', txt, 'ButtonPushedFcn', @(~,~) cb());
mkBtn(20,   'Normal',      @() setScenario("normal"));
mkBtn(146,  'Bradycardia', @() setScenario("bradycardia"));
mkBtn(272,  'Tachycardia', @() setScenario("tachycardia"));
mkBtn(398,  'Asystole',    @() setScenario("asystole"));
mkBtn(524,  'Lead-off',    @() setScenario("lead_off"));
mkBtn(650,  'PTB-XL record', @() loadRecord());

uilabel(fig, 'Position', [20 130 200 22], 'Text', 'Alarm', 'FontWeight', 'bold');
uibutton(fig, 'Position', [20 95 150 28], 'Text', 'Acknowledge', ...
    'ButtonPushedFcn', @(~,~) doAck());
uibutton(fig, 'Position', [180 95 150 28], 'Text', 'Silence', ...
    'ButtonPushedFcn', @(~,~) doSilence());

% --- footer (SR-10) ----------------------------------------------------
uilabel(fig, 'Position', [20 30 980 26], 'Text', ...
    'SIMULATION - NOT FOR CLINICAL USE', 'FontSize', 14, 'FontWeight', 'bold', ...
    'HorizontalAlignment', 'center', 'BackgroundColor', [1 0.9 0.6], ...
    'FontColor', [0 0 0]);

% --- timer -------------------------------------------------------------
tmr = timer('ExecutionMode', 'fixedRate', 'Period', st.tick, ...
            'BusyMode', 'drop', 'TimerFcn', @(~,~) onTick());
start(tmr);

app = struct('fig', fig, 'timer', tmr);
if nargout == 0, clear app; end

    function onTick()
        [st, f] = session_step(st, cfg);
        set(lineH, 'XData', f.t, 'YData', f.ecg);
        tEnd = f.t(end);
        ax.XLim = [max(0, tEnd - st.display_s), max(st.display_s, tEnd)];

        if isnan(f.hr)
            hrTxt.Text = '--';
        else
            hrTxt.Text = sprintf('%.0f', f.hr);
        end
        rhyTxt.Text  = "rhythm: " + f.label;
        qualTxt.Text = "quality: " + f.quality;

        if f.active
            txt = upper(string(f.cause));
            if f.silenced
                txt = txt + sprintf('  (SILENCED %ds)', round(f.remaining));
            elseif f.priority == 1
                txt = txt + '  -  HIGH PRIORITY';
            else
                txt = txt + '  -  MEDIUM PRIORITY';
            end
            banner.Text = txt;
            if f.priority == 1
                banner.BackgroundColor = [0.95 0.75 0.75];
            else
                banner.BackgroundColor = [1 0.92 0.65];
            end
        else
            banner.Text = 'NO ALARM';
            banner.BackgroundColor = [0.92 0.92 0.92];
        end
    end

    function setScenario(name)
        st = session_scenario(st, name);
        banner.Text = 'NO ALARM';
        banner.BackgroundColor = [0.92 0.92 0.92];
    end

    function loadRecord()
        % UC-08 alt. 3a: play a recorded patient ECG (PTB-XL) instead of
        % the generator. The record must have been fetched with FETCH_PTBXL.
        try
            [s, info] = load_ptbxl(cfg.ptbxl_demo_id, cfg);
        catch err
            uialert(fig, err.message, 'PTB-XL record not available');
            return;
        end
        st = session_record(st, s, "ptbxl:" + info.ecg_id);
        banner.Text = 'NO ALARM';
        banner.BackgroundColor = [0.92 0.92 0.92];
    end

    function doAck()
        st.alarm = alarm_ack(st.alarm);
    end

    function doSilence()
        st.alarm = alarm_silence(st.alarm, cfg, st.t);
    end

    function onClose()
        stop(tmr); delete(tmr); delete(fig);
    end
end
