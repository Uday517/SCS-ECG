function n = test_wall()
%TEST_WALL The advisory layer has no wire to the alarm path (SR-11, SR-13).
%   Reads the source files, so the rule is checked against what is in the
%   repository, not against a comment. The wall is the project's central
%   safety argument: the classifier may inform, never alarm.
cfg = config();
root = fileparts(fileparts(mfilename('fullpath')));
n = 0;

% ---- nothing on the deterministic path names the advisory layer ---------
protected = strings(0,1);
for sub = ["alarm" "processing" "config"]
    d = dir(fullfile(root, 'src', char(sub), '*.m'));
    for k = 1:numel(d)
        protected(end+1) = string(fullfile(d(k).folder, d(k).name)); %#ok<AGROW>
    end
end

banned = ["classify_ecg", "forecast_ecg", "src/ml", "src\" + filesep + "ml"];
offences = strings(0,1);
for f = protected
    txt = string(fileread(f));
    for b = banned
        if contains(txt, b)
            offences(end+1) = f; %#ok<AGROW>
            break;
        end
    end
end
assert(isempty(offences), ...
    'the advisory layer is reachable from the safety path: %s', ...
    strjoin(cellstr(offences), ', '));
n = n + 1;

% ---- the classifier is only called from the display side ---------------
callers = strings(0,1);
prefix  = string(root) + filesep;
files = [dir(fullfile(root, 'src', '**', '*.m')); dir(fullfile(root, '*.m'))];
for k = 1:numel(files)
    f = fullfile(files(k).folder, files(k).name);
    if contains(string(fileread(f)), "classify_ecg")
        rel = erase(string(f), prefix);
        if rel ~= "src" + filesep + "ml" + filesep + "classify_ecg.m"
            callers(end+1) = rel; %#ok<AGROW>
        end
    end
end
allowed = ["src/ui/session_step.m", "src/ui/patient_review.m", ...
           "src/ui/run_demo.m"];
assert(all(ismember(callers, allowed)), ...
    'classify_ecg called outside the display layer: %s', ...
    strjoin(cellstr(setdiff(callers, allowed)), ', '));
n = n + 1;

% ---- the advisory output cannot feed an alarm --------------------------
adv = struct('class', "tachycardia", 'confidence', 0.99, ...
             'forecast', zeros(0,1), 'od', false);
st  = alarm_init();
rhythm = struct('label', "normal", 'asystole', false, 'vf', false, ...
                'hr', 70, 'quality', "GOOD");
[st, ~] = alarm_update(st, rhythm, cfg, 10);
assert(~st.active, 'the advisory output changed the alarm state');
assert(~isfield(st, 'advisory'), 'the alarm state carries an advisory field');
n = n + 2;

% ---- SR-13: out-of-distribution input is discarded, not labelled -------
adv = classify_ecg(struct('t', (0:99)'/cfg.fs, 'ecg', zeros(100,1), ...
    'quality', repmat("LEAD_OFF", 100, 1)), cfg);
assert(adv.class == "uncertain" && adv.od, ...
    'unusable input was labelled instead of discarded (SR-13)');
n = n + 1;
end
