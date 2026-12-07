function demo_fetch(cfg, force)
%DEMO_FETCH Download the demonstration records once, then go offline (FR-02).
%   DEMO_FETCH()         fetch what DEMO_PATIENTS needs and build the cache
%   DEMO_FETCH(cfg)      same, with a given configuration
%   DEMO_FETCH(cfg,true) rebuild the cache from the records on disk
%
%   After this has run, ECG_MONITOR reads only local files: no network, no
%   dataset CSV parsing, no re-sampling. The records live in cfg.ptbxl_root
%   (data/ptbxl, git-ignored) and the cache in data/cache. Both are local
%   data, never committed (AGENTS.md rule 5, PTB-XL licence CC BY 4.0).
%
%   See also DEMO_PATIENTS, DEMO_SIGNALS.

if nargin < 1 || isempty(cfg), cfg = config(); end
if nargin < 2, force = false; end

P = demo_patients();
ids = P.ecg_id(P.source == "ptbxl");
ids = ids(~isnan(ids));

fprintf('Demonstration set: %d PTB-XL records, %d simulated entries.\n', ...
    numel(ids), sum(P.source == "sim"));

missing = false;
for id = ids(:)'
    if ~isfile(record_file(id, cfg)), missing = true; break; end
end

if missing
    fprintf('Downloading %d records (about 1.5 MB, one time)...\n', numel(ids));
    fetch_ptbxl(ids(:)');
else
    fprintf('All records already on disk.\n');
end

S = demo_signals(cfg, true); %#ok<NASGU>
fprintf(['Ready. The monitor now works offline: %d patients, %d simulated.\n' ...
         'Start it with:  ecg_monitor\n'], numel(S), sum(P.source == "sim"));
end

% ----------------------------------------------------------------------
function f = record_file(id, cfg)
% Same naming rule as LOAD_PTBXL: records500/00000/00001_hr.hea.
f = fullfile(cfg.ptbxl_root, sprintf('records500/%05d/%05d_hr.hea', ...
    floor(id/1000)*1000, id));
end
