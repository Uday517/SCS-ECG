function S = demo_signals(cfg, refresh)
%DEMO_SIGNALS The demonstration recordings, loaded once and kept locally.
%   S = DEMO_SIGNALS()          load the cache, build it on first use
%   S = DEMO_SIGNALS(cfg, true) rebuild it from the records on disk
%
%   S is a struct array aligned with DEMO_PATIENTS, with the table columns
%   plus s: a 10 s SignalSource struct (t, ecg at cfg.fs, quality).
%
%   Why a cache: reading a WFDB record costs about 34 ms and reading the
%   21,799-row metadata CSV costs about 0.8 s. Building it once means the
%   monitor opens, and switches patients, without touching the disk again.
%   The cache is data, not source: it lives in data/cache and is git-ignored.
%
%   The signal itself is never pre-analysed: beats, rate, rhythm and alarms
%   are computed live from these samples on every tick (SR-07), so a cached
%   record cannot change how the monitor behaves.
%
%   See also DEMO_PATIENTS, DEMO_FETCH, SESSION_RECORD.

if nargin < 1 || isempty(cfg), cfg = config(); end
if nargin < 2, refresh = false; end

P     = demo_patients();
cache = cache_file(cfg);

if ~refresh && isfile(cache)
    C = load(cache, 'version', 'S');
    if isfield(C, 'version') && C.version == cache_version() && ...
            numel(C.S) == height(P) && all(string({C.S.key}) == P.key') && ...
            all(string({C.S.label}) == P.label')
        S = C.S;
        return;
    end
end

S = build(P, cfg);
if ~isfolder(fileparts(cache))
    mkdir(fileparts(cache));
end
version = cache_version(); %#ok<NASGU>
save(cache, 'S', 'version');
end

% ----------------------------------------------------------------------
function S = build(P, cfg)
S = struct('key', {}, 'label', {}, 'dataset', {}, 'expects', {}, ...
           'note', {}, 'source', {}, 'ecg_id', {}, 'lead', {}, 's', {});

T = [];
needMeta = any(P.source == "ptbxl");

for k = 1:height(P)
    if needMeta && isempty(T)
        T = ptbxl_metadata(cfg);     % read once, pass to every record
    end

    if P.source(k) == "sim"
        [s, info] = generate_ecg(10, 75, P.key(k), cfg);
        lead = "II";
    else
        % Auto lead: the view where the beats are best found is the one the
        % monitor will display and alarm on (SR-07, PICK_LEAD).
        [s, info] = load_ptbxl(P.ecg_id(k), cfg, T, "auto");
        lead = string(info.lead);
    end

    S(k) = struct('key', P.key(k), 'label', P.label(k), ...
        'dataset', P.dataset(k), 'expects', P.expects(k), ...
        'note', P.note(k), 'source', P.source(k), ...
        'ecg_id', P.ecg_id(k), 'lead', lead, 's', s);
end
end

% ----------------------------------------------------------------------
function f = cache_file(cfg)
f = fullfile(fileparts(cfg.ptbxl_root), 'cache', 'demo_signals.mat');
end

% ----------------------------------------------------------------------
function v = cache_version()
% Bump when the stored layout or the extraction changes.
v = 4;   % the cache also stores the chosen analysis lead
end
