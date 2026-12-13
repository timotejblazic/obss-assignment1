function run_all(dataset, variant)
%RUN_ALL Izvozi zaznave obeh različic za obe zbirki ali izbrani podnabor.
% Primeri: run_all(), run_all('mit'), run_all('ltst', 'baseline').
if nargin < 1, dataset = 'all'; end
if nargin < 2, variant = 'both'; end
dataset = validatestring(dataset, {'all','mit','ltst'});
variant = validatestring(variant, {'both','baseline','improved'});
if strcmp(variant, 'both')
    variants = {'baseline','improved'};
else
    variants = {variant};
end

root = fileparts(mfilename('fullpath'));
folders = struct('mit', 'mit-bih-arrhythmia', 'ltst', 'long-term-st');
for key = {'mit','ltst'}
    db = key{1};
    if ~strcmp(dataset, 'all') && ~strcmp(dataset, db), continue; end

    % Samo glavna mapa, brez podvojenih posnetkov v x_mitdb.
    folder = fullfile(root, folders.(db));
    files = dir(fullfile(folder, '*.hea'));
    assert(~isempty(files), 'Ni posnetkov v mapi %s.', folder);
    for i = 1:numel(files)
        [~, name] = fileparts(files(i).name);
        for j = 1:numel(variants)
            method = variants{j};
            [beats, info] = detect_qrs(fullfile(folder, name), [], method);
            fprintf('[%s %d/%d] %s %s: %d utripov\n', ...
                db, i, numel(files), info.name, method, numel(beats));
        end
    end
end
end
