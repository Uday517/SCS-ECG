function mitbih_fetch(ids, cfg)
%MITBIH_FETCH Download MIT-BIH records (header, signal, annotations).
%   MITBIH_FETCH() downloads the records of the validation split.
%   MITBIH_FETCH(IDS) downloads the given record ids, e.g. MITBIH_FETCH(100).
%
%   Files go to cfg.mitbih_root (data/mitbih, git-ignored): about 2 MB per
%   30 min record. PhysioNet, MIT-BIH Arrhythmia Database v1.0.0, ODC
%   Attribution licence; cite Moody and Mark (2001).
%
%   See also MITBIH_VALIDATE, READ_MITBIH.

if nargin < 1 || isempty(ids), ids = mitbih_ids(); end
if nargin < 2 || isempty(cfg), cfg = config(); end

if ~isfolder(cfg.mitbih_root), mkdir(cfg.mitbih_root); end

for id = ids(:)'
    base = fullfile(cfg.mitbih_root, sprintf('%03d', id));
    todo = {};
    for ext = {'hea', 'dat', 'atr'}
        f = sprintf('%s.%s', base, ext{1});
        if ~isfile(f), todo{end+1} = ext{1}; end %#ok<AGROW>
    end
    if isempty(todo)
        continue;
    end
    fprintf('  record %03d: fetching %s\n', id, strjoin(todo, ', '));
    for ext = todo
        url = sprintf('%s%03d.%s', cfg.mitbih_url, id, ext{1});
        out = sprintf('%s.%s', base, ext{1});
        get_with_retry(url, out, cfg);
    end
end
end

% ----------------------------------------------------------------------
function get_with_retry(url, out, cfg)
% PhysioNet occasionally answers 502 under load; three tries with a pause.
opts = weboptions('Timeout', cfg.mitbih_timeout, ...
                  'UserAgent', 'SCS-ECG course project');
last = '';
for attempt = 1:3
    try
        websave(out, url, opts);
        return;
    catch err
        last = err.message;
        pause(2 * attempt);
    end
end
error('mitbih:download', 'cannot download %s: %s', url, last);
end
