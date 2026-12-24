function res = self_test(cfg, varargin)
%SELF_TEST Start-up self-test: configuration, source, processing, output
%   (FR-18, SR-12). Runs before monitoring starts and reports every failure.
%
%   RES = SELF_TEST(CFG)
%   RES = SELF_TEST(CFG, 'Interactive', false)  % skip display and audio
%
%   RES fields
%     passed       true when every check passed
%     critical     true when every check that must pass passed
%     failed       names of the failed checks
%     checks       struct array: name, passed, critical, detail
%     audio        true when an audio output device exists
%
%   A missing audio device is not fatal for the simulation: the monitor runs
%   with the visual alarm, and the caller raises a technical fault so nobody
%   believes the sound is working. A failed configuration or a broken signal
%   chain is fatal and must lead to SAFE_STATE (SR-12).
%
%   See also SUPERVISOR_STEP, ALARM_FAULT.

if nargin < 1 || isempty(cfg), cfg = config(); end
interactive = true;
for k = 1:2:numel(varargin)
    if strcmpi(varargin{k}, 'Interactive'), interactive = varargin{k+1}; end
end

res = struct('passed', true, 'critical', true, 'failed', strings(1, 0), ...
             'checks', struct('name', {}, 'passed', {}, 'critical', {}, ...
                              'detail', {}), 'audio', false);

% ---- 1. configuration (SR-03, SR-12) -----------------------------------
res = add_check(res, "configuration", true, ...
    @() validate_config(cfg), "config.m accepted by validate_config");

% ---- 2. signal source and processing chain (FR-01, FR-05) ---------------
res = add_check(res, "signal source", true, @() check_source(cfg), ...
    "10 s of normal sinus rhythm detected with the expected rate");

% ---- 3. display (FR-18) -------------------------------------------------
if interactive
    res = add_check(res, "display", false, @() check_display(), ...
        "a figure can be created and painted");
end

% ---- 4. alarm sound (FR-09, FR-18) --------------------------------------
if interactive
    [ok, detail] = check_audio(cfg);
    res = add_check(res, "alarm sound", false, @() assert_audio(ok), detail);
    res.audio = ok;
else
    res.checks(end+1) = struct('name', "alarm sound", 'passed', true, ...
        'critical', false, 'detail', "not tested (headless)");
end

res.failed = string({res.checks(~[res.checks.passed]).name});
res.passed = isempty(res.failed);
crit       = res.checks([res.checks.critical]);
res.critical = all([crit.passed]);
end

% ----------------------------------------------------------------------
function res = add_check(res, name, critical, fn, detail)
passed = true;
try
    fn();
catch
    passed = false;
end
res.checks(end+1) = struct('name', string(name), 'passed', passed, ...
    'critical', logical(critical), 'detail', string(detail));
end

% ----------------------------------------------------------------------
function check_source(cfg)
[s, ~] = generate_ecg(10, 75, "normal", cfg);
beats  = detect_qrs(s, cfg);
assert(beats.n >= 8, 'self test: the signal source produced too few beats');
hr = median(beats.HR);
assert(abs(hr - 75) < 10, 'self test: the detected rate is implausible');
end

% ----------------------------------------------------------------------
function check_display()
f = uifigure('Visible', 'off');
drawnow;
delete(f);
end

% ----------------------------------------------------------------------
function [ok, detail] = check_audio(cfg)
ok = false;
detail = "no audio output device";
try
    n = audiodevinfo;
    ok = numel(n.output) >= 1;
    if ok
        detail = sprintf("%d audio output device(s); %d Hz tone pattern", ...
            numel(n.output), cfg.audio_fs);
    end
catch
    ok = false;
end
end

% ----------------------------------------------------------------------
function assert_audio(ok)
assert(ok, 'self test: no alarm audio device');
end
