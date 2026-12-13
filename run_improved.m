function [summary, comparison] = run_improved(dataset)
%RUN_IMPROVED Zaženi novo različico in primerjaj z arhivom osnovne metode.
% run_improved(), run_improved('mit') ali run_improved('ltst').
if nargin < 1, dataset = 'all'; end
dataset = validatestring(dataset, {'all','mit','ltst'});
root = fileparts(mfilename('fullpath'));
archive = fullfile(root,'results','baseline_2026-12-13');
out = fullfile(root,'output','improved');
keys = ["mit","ltst"];
if ~strcmp(dataset,'all'), keys = string(dataset); end

% Arhiv je samo za primerjavo. Detektor do njega nima dostopa.
baseline = table();
for key = keys
    file = fullfile(archive,key+"_metrics.csv");
    opts = detectImportOptions(file);
    opts = setvartype(opts,{'Dataset','Record','Lead'},'string');
    part = readtable(file,opts);
    assert(all(part.Dataset == key) && numel(unique(part.Record)) == height(part), ...
        'Napačna zbirka ali podvojen zapis v %s.',file);
    baseline = [baseline; part]; %#ok<AGROW>
end

test_improved();
current = run_all(dataset,'improved');
% Poravnaj po imenu zapisa znotraj zbirke, ne po vrstnem redu v CSV.
baseline = sortrows(baseline,{'Dataset','Record'});
current = sortrows(current,{'Dataset','Record'});
assert(isequal(baseline.Dataset,current.Dataset) && isequal(baseline.Record,current.Record), ...
    'Seznama posnetkov v arhivu in novem zagonu se razlikujeta.');
assert(isequal(baseline.Fs,current.Fs) && isequal(baseline.Lead,current.Lead) ...
    && isequal(baseline.TP+baseline.FN,current.TP+current.FN), ...
    'Frekvenca, odvod ali število referenčnih utripov se razlikuje.');

comparison = [current(:,{'Dataset','Record'}), differences(baseline,current)];
writetable(comparison,fullfile(out,[dataset '_comparison.csv']));
summary = table();
for key = keys
    mask = current.Dataset == key;
    old = totals(baseline(mask,:));
    new = totals(current(mask,:));
    row = [table(key,nnz(mask),'VariableNames',{'Dataset','Records'}), ...
           differences(old,new)];
    summary = [summary; row]; %#ok<AGROW>
    fprintf('\n%s (%d posnetkov)  osnovna -> izboljšana\n',key,nnz(mask));
    fprintf('  Se  %.4f%% -> %.4f%% (%+.4f odstotne točke)\n',old.Se,new.Se,row.DeltaSe);
    fprintf('  +P  %.4f%% -> %.4f%% (%+.4f odstotne točke)\n',old.Pplus,new.Pplus,row.DeltaPplus);
    fprintf('  FP  %d -> %d    FN  %d -> %d\n',old.FP,new.FP,old.FN,new.FN);
end
writetable(summary,fullfile(out,[dataset '_comparison_summary.csv']));
fprintf('Rezultati in primerjava so v %s\n',out);
end

function s = totals(t)
s.TP = sum(t.TP);
s.FP = sum(t.FP);
s.FN = sum(t.FN);
s.Se = 100*s.TP/(s.TP+s.FN);
s.Pplus = 100*s.TP/(s.TP+s.FP);
end

function d = differences(a,b)
% Razliki v odstotnih točkah, pozitivna vrednost pomeni boljši rezultat.
d = table(a.Se,b.Se,b.Se-a.Se,a.Pplus,b.Pplus,b.Pplus-a.Pplus, ...
    a.TP,b.TP,a.FP,b.FP,a.FN,b.FN, 'VariableNames', ...
    {'BaseSe','NewSe','DeltaSe','BasePplus','NewPplus','DeltaPplus', ...
     'BaseTP','NewTP','BaseFP','NewFP','BaseFN','NewFN'});
end
