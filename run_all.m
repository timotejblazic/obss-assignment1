function results = run_all(dataset, variant)
%RUN_ALL Obdelaj obe zbirki ali samo run_all('mit') / run_all('ltst').
if nargin < 1, dataset = 'all'; end
if nargin < 2, variant = 'baseline'; end
variant = validatestring(variant, {'baseline','improved'});
dataset = validatestring(dataset, {'all','mit','ltst'});
root = fileparts(mfilename('fullpath'));
out = fullfile(root,'output',variant);
if ~isfolder(out), mkdir(out); end
results = table();
totals = table();
folders = {'mit-bih-arrhythmia','long-term-st'};
keys = {'mit','ltst'};
for k = 1:2
    if ~strcmp(dataset,'all') && ~strcmp(dataset,keys{k}), continue; end
    % Samo glavna mapa, brez podvojenih posnetkov v x_mitdb.
    files = dir(fullfile(root,folders{k},'*.hea'));
    assert(~isempty(files), 'Ni posnetkov v mapi %s.',folders{k});
    rows = cell(numel(files),1);
    csv = fullfile(out,[keys{k} '_metrics.csv']);
    for i = 1:numel(files)
        [~,name] = fileparts(files(i).name);
        [beats, info] = detect_qrs(fullfile(files(i).folder,name),out,variant);
        if strcmp(variant,'improved')
            assert(all(diff(beats) >= round(0.20*info.fs)), ...
                'Prekratek razmik med zaznavami v %s.',name);
        end
        % Ocenimo dejanski binarni izhod in preverimo pretvorbo iz ASCII.
        det = read_beats([info.output '.qrs']);
        assert(isequal(det(:),beats(:)), 'Pretvorba %s.qrs ni uspela.',name);
        ref = read_beats([info.base '.atr']);
        s = evaluate_qrs(ref,det,info.fs);
        rows{i} = table(string(keys{k}),string(name),string(info.lead),info.fs, ...
            s.TP,s.FP,s.FN,s.Se,s.Pplus, 'VariableNames', ...
            {'Dataset','Record','Lead','Fs','TP','FP','FN','Se','Pplus'});
        fprintf('[%s %d/%d] %s  TP=%d FP=%d FN=%d  Se=%.3f%% +P=%.3f%%\n', ...
            keys{k},i,numel(files),name,s.TP,s.FP,s.FN,s.Se,s.Pplus);
        if i == 1
            writetable(rows{i},csv);
        else
            writetable(rows{i},csv,'WriteMode','append','WriteVariableNames',false);
        end
    end
    part = vertcat(rows{:});
    tp = sum(part.TP);
    fp = sum(part.FP);
    fn = sum(part.FN);
    se = 100*tp/(tp+fn);
    pp = 100*tp/(tp+fp);
    fprintf('%s skupaj: TP=%d FP=%d FN=%d  Se=%.4f%% +P=%.4f%%\n', ...
        keys{k},tp,fp,fn,se,pp);
    summary = table(string(keys{k}),height(part),tp,fp,fn,se,pp, ...
        'VariableNames',{'Dataset','Records','TP','FP','FN','Se','Pplus'});
    totals = [totals; summary]; %#ok<AGROW>
    results = [results; part]; %#ok<AGROW>
end
writetable(totals,fullfile(out,[dataset '_summary.csv']));
end
