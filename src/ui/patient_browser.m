function app = patient_browser(show)
%PATIENT_BROWSER Interactive viewer to cycle through PTB-XL patient ECGs.
%   PATIENT_BROWSER() opens the window (UC-09 quick check, UC-08 alt. 3a):
%     left    the 21,799 PTB-XL patients: search, quick filters, download
%             state; Previous / Next, or Up / Down in the list
%     centre  the selected ECG on ECG-paper grid with the detected beats,
%             any of the 12 leads; Play scrolls it like the bedside monitor
%             with live alarms, Acknowledge and Silence
%     right   patient data, the cardiologists' labels from the dataset, and
%             the monitor's own deterministic analysis of lead II
%   A patient that is not on disk is downloaded when selected (120 kB).
%
%   PATIENT_BROWSER(false) builds the window invisibly (scripted checks).
%   APP = PATIENT_BROWSER(...) returns handles for scripted use:
%       app.fig, app.select(ecgId), app.next(), app.prev(),
%       app.lead(name), app.filter(name), app.search(text),
%       app.play(tf), app.state()
%
%   The analysis is the deterministic chain (DETECT_QRS, RHYTHM_RULES). The
%   dataset labels are shown beside it for comparison and never feed the
%   alarm path (SR-11, SR-13). Every screen carries the SR-10 banner.
%
%   See also PATIENT_REVIEW, LIVE_MONITOR, FETCH_PTBXL.

if nargin < 1 || isempty(show), show = true; end

cfg = config();
LEADS = ["I" "II" "III" "AVR" "AVL" "AVF" "V1" "V2" "V3" "V4" "V5" "V6"];
GREY = [0.92 0.92 0.92]; RED = [0.95 0.75 0.75]; YELLOW = [1 0.92 0.65];

% ---- data ------------------------------------------------------------
if ~isfile(fullfile(cfg.ptbxl_root, "ptbxl_database.csv"))
    fprintf('First start: downloading the PTB-XL patient list (6.6 MB)...\n');
    fetch_ptbxl(cfg.ptbxl_demo_id, cfg);
end
T   = ptbxl_metadata(cfg);
S   = ptbxl_statements(cfg);
rel = T.("filename_" + cfg.ptbxl_records);
onDisk   = on_disk(rel, cfg);
codesTxt = regexprep(regexprep(T.scp_codes, "[{}' ]", ""), ":[0-9.]+", "");

% ---- state -------------------------------------------------------------
rows = (1:height(T))';      % rows of T shown in the list
pos  = 0;                   % selected position in VIEW
cur  = [];                  % PATIENT_REVIEW result of the selected patient
st   = [];                  % monitor session while playing
tmr  = [];

% ---- window ------------------------------------------------------------
fig = uifigure('Name', 'ECG Patient Browser - SIMULATION', ...
    'Position', [60 60 1360 800], 'Visible', onoff(show));
fig.CloseRequestFcn = @(~,~) onClose();
root = uigridlayout(fig, [3 1], 'RowHeight', {38, '1x', 28}, ...
    'Padding', [8 8 8 8], 'RowSpacing', 6);

banner = uilabel(root, 'Text', 'REVIEW MODE', 'FontSize', 16, ...
    'FontWeight', 'bold', 'HorizontalAlignment', 'center', ...
    'BackgroundColor', GREY);

body = uigridlayout(root, [1 3], 'ColumnWidth', {360, '1x', 300}, ...
    'Padding', [0 0 0 0], 'ColumnSpacing', 8);

uilabel(root, 'Text', 'SIMULATION - NOT FOR CLINICAL USE', 'FontSize', 13, ...
    'FontWeight', 'bold', 'HorizontalAlignment', 'center', ...
    'BackgroundColor', [1 0.9 0.6]);                                    % SR-10

% ---- left: patient list -------------------------------------------------
left = uipanel(body, 'Title', 'Patients (PTB-XL)', 'FontWeight', 'bold');
lg = uigridlayout(left, [6 1], 'RowHeight', {26, 26, 22, '1x', 20, 30}, ...
    'Padding', [6 6 6 6], 'RowSpacing', 5);

filterDd = uidropdown(lg, 'Items', filter_items(S), ...
    'ValueChangedFcn', @(~,~) applyFilter());
searchEf = uieditfield(lg, 'text', 'Placeholder', ...
    'Search: patient ID or code (e.g. 351, AFIB, IMI)', ...
    'ValueChangedFcn', @(~,~) applyFilter());
diskCb = uicheckbox(lg, 'Text', 'Downloaded only', ...
    'ValueChangedFcn', @(~,~) applyFilter());
tbl = uitable(lg, 'SelectionType', 'row', 'Multiselect', 'off', ...
    'RowName', {}, ...
    'ColumnWidth', {52, 40, 34, '1x', 44}, ...
    'SelectionChangedFcn', @(~,~) onTablePick());
countLbl = uilabel(lg, 'Text', '', 'FontColor', [0.35 0.35 0.35]);
nav = uigridlayout(lg, [1 2], 'Padding', [0 0 0 0]);
uibutton(nav, 'Text', '< Previous', 'ButtonPushedFcn', @(~,~) step(-1));
uibutton(nav, 'Text', 'Next >', 'ButtonPushedFcn', @(~,~) step(+1));

% ---- centre: ECG ---------------------------------------------------------
mid = uigridlayout(body, [3 1], 'RowHeight', {30, '1x', 22}, ...
    'Padding', [0 0 0 0], 'RowSpacing', 4);
bar = uigridlayout(mid, [1 7], 'Padding', [0 0 0 0], ...
    'ColumnWidth', {40, 80, '1x', 90, 110, 100, 90});
uilabel(bar, 'Text', 'Lead');
leadDd = uidropdown(bar, 'Items', LEADS, 'Value', cfg.ptbxl_lead, ...
    'ValueChangedFcn', @(~,~) redraw());
uilabel(bar, 'Text', '');
playBtn = uibutton(bar, 'state', 'Text', 'Play', ...
    'ValueChangedFcn', @(b,~) setPlay(b.Value));
ackBtn = uibutton(bar, 'Text', 'Acknowledge', 'Enable', 'off', ...
    'ButtonPushedFcn', @(~,~) doAck());
silBtn = uibutton(bar, 'Text', 'Silence', 'Enable', 'off', ...
    'ButtonPushedFcn', @(~,~) doSilence());
uibutton(bar, 'Text', 'Help', 'ButtonPushedFcn', @(~,~) showHelp());

ax = uiaxes(mid);
style_paper(ax, cfg);
caption = uilabel(mid, 'Text', '', 'FontColor', [0.35 0.35 0.35]);

% ---- right: patient and analysis -------------------------------------
right = uigridlayout(body, [3 1], 'RowHeight', {130, '1x', 250}, ...
    'Padding', [0 0 0 0], 'RowSpacing', 8);

pp = uipanel(right, 'Title', 'Patient', 'FontWeight', 'bold');
pg = uigridlayout(pp, [2 1], 'RowHeight', {34, '1x'}, 'Padding', [8 4 8 4]);
nameLbl = uilabel(pg, 'Text', '-', 'FontSize', 20, 'FontWeight', 'bold');
metaLbl = uilabel(pg, 'Text', '', 'VerticalAlignment', 'top', 'WordWrap', 'on');

dp = uipanel(right, 'Title', 'Cardiologist report (PTB-XL label)', 'FontWeight', 'bold');
dg = uigridlayout(dp, [1 1], 'Padding', [4 4 4 4]);
findTa = uitextarea(dg, 'Editable', 'off', 'FontName', 'Consolas');

ap = uipanel(right, 'Title', 'Monitor analysis (deterministic)', 'FontWeight', 'bold');
ag = uigridlayout(ap, [5 1], 'RowHeight', {20, 56, 24, 24, '1x'}, ...
    'Padding', [8 4 8 4], 'RowSpacing', 2);
uilabel(ag, 'Text', 'HEART RATE  [bpm]', 'FontColor', [0.35 0.35 0.35]);
hrLbl   = uilabel(ag, 'Text', '--', 'FontSize', 44, 'FontWeight', 'bold');
rhyLbl  = uilabel(ag, 'Text', 'rhythm: --', 'FontSize', 14, 'FontWeight', 'bold');
qualLbl = uilabel(ag, 'Text', 'quality: --');
advLbl  = uilabel(ag, 'Text', '', 'WordWrap', 'on', 'VerticalAlignment', 'top', ...
    'FontColor', [0.25 0.25 0.6]);

% ---- start -------------------------------------------------------------
applyFilter();
first = find(onDisk, 1);
if isempty(first), first = find(T.ecg_id == cfg.ptbxl_demo_id, 1); end
selectRow(first);

app = struct('fig', fig, 'select', @selectId, 'next', @() step(+1), ...
    'prev', @() step(-1), 'lead', @setLead, 'filter', @setFilter, ...
    'search', @setSearch, 'play', @setPlay, 'state', @getState);
if nargout == 0, clear app; end

% =====================================================================
    function applyFilter()
        keep = true(height(T), 1);
        f = string(filterDd.Value);
        code = extractBetween(f, "(", ")");
        if ~isempty(code)
            code = code(1);
            if startsWith(f, "Class")
                members = S.code(S.diagnostic_class == code);
            else
                members = code;
            end
            hit = false(height(T), 1);
            for m = members(:)'
                hit = hit | contains(T.scp_codes, "'" + m + "'");
            end
            keep = keep & hit;
        end
        q = upper(strtrim(string(searchEf.Value)));
        if q ~= ""
            if ~isnan(str2double(q))
                keep = keep & T.ecg_id == str2double(q);
            else
                keep = keep & contains(upper(codesTxt), q);
            end
        end
        if diskCb.Value
            keep = keep & onDisk;
        end
        rows = find(keep);
        tbl.Data = table(T.ecg_id(rows), age_text(T.age(rows), cfg), ...
            sex_text(T.sex(rows)), codesTxt(rows), disk_text(onDisk(rows)), ...
            'VariableNames', {'ID', 'Age', 'Sex', 'Findings', 'Disk'});
        countLbl.Text = sprintf('%d of %d patients, %d downloaded', ...
            numel(rows), height(T), nnz(onDisk));
        % Keep the current patient selected if it is still in the list.
        pos = 0;
        if ~isempty(cur)
            p = find(T.ecg_id(rows) == cur.info.ecg_id, 1);
            if ~isempty(p)
                pos = p;
                tbl.Selection = p;
            end
        end
    end

    function onTablePick()
        if isempty(tbl.Selection), return; end
        p = tbl.Selection(1);
        if p ~= pos
            pos = p;
            selectRow(rows(pos));
        end
    end

    function step(d)
        if isempty(rows), return; end
        p = min(max(pos + d, 1), numel(rows));
        if p == pos, return; end
        pos = p;
        tbl.Selection = pos;
        scroll(tbl, 'row', pos);
        selectRow(rows(pos));
    end

    function selectId(id)
        row = find(T.ecg_id == id, 1);
        if isempty(row)
            error('ui:unknownPatient', 'ecg_id %d is not in PTB-XL', id);
        end
        selectRow(row);
        p = find(rows == row, 1);
        if ~isempty(p)
            pos = p;
            tbl.Selection = p;
            scroll(tbl, 'row', p);
        end
    end

    function selectRow(row)
        if isempty(row), return; end
        setPlay(false);
        id = T.ecg_id(row);
        if ~onDisk(row)
            dlg = [];
            if strcmp(fig.Visible, 'on')
                dlg = uiprogressdlg(fig, 'Title', 'Downloading', 'Indeterminate', 'on', ...
                    'Message', sprintf('Patient %d from PhysioNet (120 kB)...', id));
            end
            try
                fetch_ptbxl(id, cfg, T);
            catch err
                if ~isempty(dlg), close(dlg); end
                alert(err.message, 'Download failed');
                return;
            end
            if ~isempty(dlg), close(dlg); end
            onDisk(row) = true;
            p = find(rows == row, 1);
            if ~isempty(p), tbl.Data{p, 5} = "yes"; end
            countLbl.Text = sprintf('%d of %d patients, %d downloaded', ...
                numel(rows), height(T), nnz(onDisk));
        end
        try
            cur = patient_review(id, cfg, T, S);
        catch err
            alert(err.message, sprintf('Patient %d cannot be shown', id));
            return;
        end
        showPatient();
        redraw();
    end

    function showPatient()
        i = cur.info;
        nameLbl.Text = sprintf('Patient %d', i.ecg_id);
        fold = field_or(i, 'strat_fold', NaN);
        metaLbl.Text = sprintf(['%s, %s\nDataset fold %d (%s)\nRecord %s, %g Hz, ' ...
            'analysed lead %s'], age_text(field_or(i, 'age', NaN), cfg), ...
            sex_long(field_or(i, 'sex', NaN)), fold, fold_use(fold, cfg), ...
            i.file, i.fs_record, i.lead);

        F = cur.findings;
        lines = strings(height(F), 1);
        for k = 1:height(F)
            lik = "";
            if F.likelihood(k) > 0, lik = sprintf('%3.0f%%', F.likelihood(k)); end
            lines(k) = sprintf('%-6s %4s  %s', F.code(k), lik, F.description(k));
        end
        flags = ["baseline_drift" "static_noise" "burst_noise" "electrodes_problems"];
        for f = flags
            v = field_or(i, char(f), missing);
            % PTB-XL stores these as free text with stray commas, e.g. ", V6".
            if ~ismissing(v)
                v = regexprep(regexprep(string(v), '\s*,[\s,]*', ', '), '^[\s,]+|[\s,]+$', '');
            end
            if ~ismissing(v) && v ~= ""
                lines(end+1) = sprintf('note: %s on %s', strrep(f, "_", " "), v); %#ok<AGROW>
            end
        end
        if isempty(lines), lines = "(no statements)"; end
        findTa.Value = lines;

        b = cur.beats;
        showNumbers(cur.rhythm.hr, cur.rhythm.label, cur.s.quality(1));
        a = cur.advisory;
        if a.class == "unknown"
            advLbl.Text = sprintf(['%d beats detected in 10 s.\nAdvisory classifier: ' ...
                'not trained yet (issue #6).'], b.n);
        else
            advLbl.Text = sprintf('%d beats detected in 10 s.\nAdvisory: %s (%.0f%%), advisory only.', ...
                b.n, a.class, 100 * a.confidence);
        end
    end

    function showNumbers(hr, label, quality)
        if isnan(hr), hrLbl.Text = '--'; else, hrLbl.Text = sprintf('%.0f', hr); end
        rhyLbl.Text  = "rhythm: " + label;
        qualLbl.Text = "signal quality: " + quality;
    end

    function redraw()
        if isempty(cur) || ~isempty(st), return; end
        lead = string(leadDd.Value);
        s = cur.s;
        if lead ~= cur.info.lead
            c = cfg; c.ptbxl_lead = lead;
            try
                s = load_ptbxl(cur.info.ecg_id, c, T);
            catch err
                alert(err.message, 'Lead not available');
                return;
            end
        end
        cla(ax);
        plot(ax, s.t, s.ecg, 'Color', [0.05 0.1 0.35], 'LineWidth', 1);
        hold(ax, 'on');
        major = cfg.paper_major_mm / cfg.gain;
        yl = paper_ylim(s.ecg, cfg);
        if ~isempty(cur.beats.t_R)
            plot(ax, cur.beats.t_R, repmat(yl(2) - major/2, size(cur.beats.t_R)), ...
                'v', 'MarkerFaceColor', [0.85 0.1 0.1], 'MarkerEdgeColor', 'none', ...
                'MarkerSize', 7);
        end
        hold(ax, 'off');
        set_paper_ticks(ax, cfg, [0 s.t(end)], yl);
        ax.Title.String = sprintf('Patient %d - lead %s - 10 s record', ...
            cur.info.ecg_id, lead);
        caption.Text = sprintf(['Red marks: %d beats found by the detector on lead %s. ' ...
            'Grid: %g mm/s, %g mm/mV (big square %g s x %g mV).'], ...
            cur.beats.n, cur.info.lead, cfg.sweep_speed, cfg.gain, ...
            cfg.paper_major_mm / cfg.sweep_speed, major);
        if cur.lowVoltage
            % Issue #4: the detector's absolute floor can miss low-voltage
            % beats, which would otherwise look like a clinical finding.
            caption.Text = [char(caption.Text) sprintf( ...
                '\nLOW VOLTAGE record (%.2f mV p-p): the detector may under-sense it.', ...
                cur.voltage)];
            setBanner(sprintf(['REVIEW MODE - LOW VOLTAGE %.2f mV p-p: ' ...
                'the detector may under-sense this record (issue #4)'], ...
                cur.voltage), YELLOW);
        else
            setBanner('REVIEW MODE - press Play to run it on the monitor', GREY);
        end
    end

    % ---- live playback (the monitor engine) ---------------------------
    function setPlay(on)
        if on && isempty(st) && ~isempty(cur)
            st = session_init(cfg);
            st = session_record(st, cur.s, "ptbxl:" + cur.info.ecg_id);
            cla(ax);
            lineH = plot(ax, nan, nan, 'Color', [0.05 0.1 0.35], 'LineWidth', 1);
            set_paper_ticks(ax, cfg, [0 st.duration], paper_ylim(cur.s.ecg, cfg));
            ax.Title.String = sprintf('Patient %d - lead %s - live', ...
                cur.info.ecg_id, cur.info.lead);
            caption.Text = 'Playing the record in a loop through the monitor engine.';
            playBtn.Value = true; playBtn.Text = 'Pause';
            ackBtn.Enable = 'on'; silBtn.Enable = 'on'; leadDd.Enable = 'off';
            tmr = timer('ExecutionMode', 'fixedRate', 'Period', st.tick, ...
                'BusyMode', 'drop', 'TimerFcn', @(~,~) onTick(lineH));
            start(tmr);
        elseif ~on && ~isempty(st)
            stopTimer();
            st = [];
            playBtn.Value = false; playBtn.Text = 'Play';
            ackBtn.Enable = 'off'; silBtn.Enable = 'off'; leadDd.Enable = 'on';
            if ~isempty(cur), showPatient(); redraw(); end
        end
        playBtn.Value = ~isempty(st);
    end

    function onTick(lineH)
        if isempty(st) || ~isvalid(fig), return; end
        [st, f] = session_step(st, cfg);
        set(lineH, 'XData', f.t, 'YData', f.ecg);
        tEnd = f.t(end);
        ax.XLim = [max(0, tEnd - st.display_s), max(st.display_s, tEnd)];
        showNumbers(f.hr, f.label, f.quality);
        if f.active
            txt = upper(string(f.cause));
            if f.silenced
                txt = txt + sprintf('  (SILENCED %ds)', round(f.remaining));
            elseif st.alarm.acknowledged
                txt = txt + '  (ACKNOWLEDGED)';
            end
            prio = "MEDIUM";
            colour = YELLOW;
            if f.priority == 1, prio = "HIGH"; colour = RED; end
            setBanner(prio + " PRIORITY ALARM: " + txt, colour);  % FR-09: text and colour
        else
            setBanner('LIVE - no alarm', GREY);
        end
    end

    function doAck()
        if ~isempty(st), st.alarm = alarm_ack(st.alarm); end
    end

    function doSilence()
        if ~isempty(st), st.alarm = alarm_silence(st.alarm, cfg, st.t); end
    end

    % ---- small helpers ---------------------------------------------------
    function setBanner(txt, colour)
        banner.Text = txt;
        banner.BackgroundColor = colour;
    end

    function setLead(name)
        leadDd.Value = upper(string(name));
        redraw();
    end

    function setFilter(name)
        items = string(filterDd.Items);
        k = find(startsWith(items, string(name), 'IgnoreCase', true), 1);
        if isempty(k), error('ui:unknownFilter', 'No filter "%s"', name); end
        filterDd.Value = filterDd.Items{k};
        applyFilter();
    end

    function setSearch(text)
        searchEf.Value = char(text);
        applyFilter();
    end

    function s = getState()
        s = struct('ecg_id', NaN, 'listed', numel(rows), 'position', pos, ...
            'playing', ~isempty(st), 'banner', string(banner.Text), ...
            'hr', string(hrLbl.Text), 'rhythm', string(rhyLbl.Text));
        if ~isempty(cur), s.ecg_id = cur.info.ecg_id; end
    end

    function showHelp()
        uialert(fig, sprintf(['Pick a patient in the list (Up/Down keys work there) ' ...
            'or use Previous / Next. Patients not yet on disk are downloaded ' ...
            'from PhysioNet when selected.\n\nThe ECG shows one 10 s record on ' ...
            'ECG paper; red marks are the beats the detector found. Choose ' ...
            'another lead at the top.\n\nPlay runs the record through the ' ...
            'monitor engine with live alarms; Acknowledge and Silence act on ' ...
            'the alarm.\n\nRight: the cardiologists'' labels from PTB-XL ' ...
            'beside the monitor''s own analysis. They are compared, never ' ...
            'combined: the alarm path is deterministic (SR-11).']), ...
            'How to use', 'Icon', 'info');
    end

    function alert(msg, title)
        if strcmp(fig.Visible, 'on')
            uialert(fig, msg, title);
        else
            warning('ui:patientBrowser', '%s: %s', title, msg);
        end
    end

    function stopTimer()
        if ~isempty(tmr) && isvalid(tmr)
            stop(tmr); delete(tmr);
        end
        tmr = [];
    end

    function onClose()
        stopTimer();
        delete(fig);
    end
end

% ======================================================================
function items = filter_items(S)
% Quick filters: common rhythm findings, then the five diagnostic classes.
items = ["All patients", "Normal ECG (NORM)", "Atrial fibrillation (AFIB)", ...
    "Atrial flutter (AFLT)", "Sinus bradycardia (SBRAD)", ...
    "Sinus tachycardia (STACH)", "Ventricular premature beats (PVC)", ...
    "Low QRS voltage (LVOLT)"];
classes = unique(S.diagnostic_class(S.diagnostic_class ~= ""), 'stable');
known = ["NORM" "MI" "STTC" "CD" "HYP"];
names = ["normal", "myocardial infarction", "ST/T change", ...
         "conduction disturbance", "hypertrophy"];
for c = classes(:)'
    label = c;
    k = find(known == c, 1);
    if ~isempty(k), label = names(k); end
    items(end+1) = "Class: " + label + " (" + c + ")"; %#ok<AGROW>
end
items = cellstr(items);
end

function d = on_disk(rel, cfg)
% One directory scan instead of 21,799 file checks.
files = dir(fullfile(cfg.ptbxl_root, '**', '*.hea'));
names = string({files.name});
d = ismember(regexprep(rel, '.*/', '') + ".hea", names);
end

function t = age_text(age, cfg)
t = string(age);
t(age >= cfg.ptbxl_age_capped) = "90+";
t(isnan(age)) = "?";
end

function t = sex_text(sex)
% PTB-XL: 0 = male, 1 = female.
t = repmat("?", size(sex));
t(sex == 0) = "M";
t(sex == 1) = "F";
end

function t = sex_long(sex)
t = "sex unknown";
if sex == 0, t = "male"; elseif sex == 1, t = "female"; end
end

function t = disk_text(d)
t = repmat("", size(d));
t(d) = "yes";
end

function t = fold_use(fold, cfg)
% Patient-respecting folds (data/README.md): the rest are for training.
t = "training";
if fold == cfg.ptbxl_fold_val
    t = "validation";
elseif fold == cfg.ptbxl_fold_test
    t = "test - do not train on it";
end
end

function v = field_or(s, name, default)
v = default;
if isfield(s, name), v = s.(name); end
end

function yl = paper_ylim(x, cfg)
% Whole big squares around the trace, one spare square above and below.
major = cfg.paper_major_mm / cfg.gain;
yl = [floor(min(x) / major) - 1, ceil(max(x) / major) + 1] * major;
end

function v = onoff(tf)
v = 'off';
if tf, v = 'on'; end
end

function style_paper(ax, cfg)
% Pink ECG paper: 5 mm major and 1 mm minor squares (FR-04 defaults).
ax.Color = [1 0.97 0.96];
ax.XGrid = 'on'; ax.YGrid = 'on'; ax.XMinorGrid = 'on'; ax.YMinorGrid = 'on';
ax.GridColor = [0.9 0.35 0.35]; ax.GridAlpha = 0.45;
ax.MinorGridColor = [1 0.7 0.7]; ax.MinorGridAlpha = 0.45;
ax.MinorGridLineStyle = '-';
ax.XLabel.String = 'time [s]'; ax.YLabel.String = 'ECG [mV]';
ax.Box = 'on';
ax.Toolbar.Visible = 'on';
set_paper_ticks(ax, cfg, [0 10], [-1 1.5]);
end

function set_paper_ticks(ax, cfg, xl, yl)
% Major lines every paper_major_mm, minor every paper_minor_mm, converted
% with the sweep speed [mm/s] and gain [mm/mV]. Labels on whole seconds only.
xMaj = cfg.paper_major_mm / cfg.sweep_speed;
xMin = cfg.paper_minor_mm / cfg.sweep_speed;
yMaj = cfg.paper_major_mm / cfg.gain;
yMin = cfg.paper_minor_mm / cfg.gain;
xt = (floor(xl(1)/xMaj):ceil(xl(2)/xMaj)) * xMaj;
labels = repmat({''}, size(xt));
whole = abs(xt - round(xt)) < xMin/2;
labels(whole) = arrayfun(@(v) sprintf('%d', round(v)), xt(whole), 'UniformOutput', false);
ax.XTick = xt; ax.XTickLabel = labels;
ax.XAxis.MinorTickValues = (floor(xl(1)/xMin):ceil(xl(2)/xMin)) * xMin;
ax.YTick = (floor(yl(1)/yMaj):ceil(yl(2)/yMaj)) * yMaj;
ax.YAxis.MinorTickValues = (floor(yl(1)/yMin):ceil(yl(2)/yMin)) * yMin;
ax.XLim = xl; ax.YLim = yl;
end
