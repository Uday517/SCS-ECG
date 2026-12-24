function files = fetch_ptbxl(ecgIds, cfg, T)
%FETCH_PTBXL Download PTB-XL metadata and selected patient records from PhysioNet.
%   FETCH_PTBXL()             metadata + the demo record (cfg.ptbxl_demo_id)
%   FETCH_PTBXL(IDS)          metadata + the records with these ecg_id values
%   FILES = FETCH_PTBXL(...)  local record paths (without extension)
%   FETCH_PTBXL(IDS, CFG, T)  reuses the metadata table T from PTBXL_METADATA
%
%   Files go to cfg.ptbxl_root (data/ptbxl/, git-ignored) in the dataset's
%   own folder layout; files already present are not downloaded again.
%   One 500 Hz record is 120 kB; ptbxl_database.csv is about 6.6 MB.
%   For many records, download the whole dataset as a ZIP from PhysioNet and
%   unpack it into data/ptbxl/ instead (data/README.md).
%
%   PTB-XL v1.0.3, licence CC BY 4.0: cite Wagner et al. (2020),
%   Scientific Data 7:154.
%
%   See also LOAD_PTBXL, PTBXL_METADATA.

if nargin < 2 || isempty(cfg), cfg = config(); end
if nargin < 1 || isempty(ecgIds), ecgIds = cfg.ptbxl_demo_id; end

root = cfg.ptbxl_root;
if ~isfolder(root), mkdir(root); end
opts = weboptions('Timeout', cfg.ptbxl_timeout);

for name = ["ptbxl_database.csv" "scp_statements.csv"]
    download(cfg.ptbxl_url + name, fullfile(root, name), opts);
end

if nargin < 3 || isempty(T), T = ptbxl_metadata(cfg); end
col = "filename_" + cfg.ptbxl_records;
files = strings(numel(ecgIds), 1);
for k = 1:numel(ecgIds)
    r = find(T.ecg_id == ecgIds(k), 1);
    if isempty(r)
        error('signal:ptbxlUnknownId', 'ecg_id %d is not in PTB-XL %s', ...
            ecgIds(k), cfg.ptbxl_version);
    end
    rel  = T.(col)(r);
    base = fullfile(root, rel);
    if ~isfolder(fileparts(base)), mkdir(fileparts(base)); end
    for ext = [".hea" ".dat"]
        download(cfg.ptbxl_url + rel + ext, base + ext, opts);
    end
    files(k) = base;
end
fprintf('PTB-XL %s: %d record(s) available in %s\n', ...
    cfg.ptbxl_version, numel(ecgIds), root);
if nargout == 0, clear files; end
end

% ----------------------------------------------------------------------
function download(url, local, opts)
% Download to a temporary name first, so an interrupted transfer never
% leaves a truncated file that looks complete.
if isfile(local), return; end
fprintf('downloading %s\n', url);
part = local + ".part";
try
    saved = websave(char(part), char(url), opts);
catch err
    if isfile(part), delete(part); end
    error('signal:ptbxlDownload', 'Download failed for %s: %s', url, err.message);
end
movefile(saved, local);
end
