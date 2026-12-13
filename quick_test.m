function quick_test()
%QUICK_TEST Preveri branje EKG in izvoz obeh različic brez referenčnih oznak.
root = fileparts(mfilename('fullpath'));
out = fullfile(root, 'output', 'preview');
if ~isfolder(out), mkdir(out); end
assert(isempty(ligtenberg(zeros(1000,1), 250, 'baseline')));
assert(isempty(ligtenberg(zeros(1000,1), 250, 'improved')));

% Preveri tudi prazen seznam, indeks 0 in dolge razmike (SKIP).
base = tempname(out);
save_annotations(base, [], 250);
assert(isempty(fileread([base '.asc'])), 'Prazen seznam mora dati prazno datoteko .asc.');
save_annotations(base, 0, 250);
assert(strcmp(strtrim(fileread([base '.asc'])), '0'), 'Manjka utrip pri indeksu 0.');
save_annotations(base, [0; 1023; 2047; 72047], 360);
delete([base '.asc'], [base '.qrs']);

names = {'100','s20011','s30751'};
adc = [995 995 995 995 995 995 995 995; ...
       55 55 55 56 57 61 65 67; ...
       21 25 29 30 31 31 31 31];
offset = [1024 0 0];
for k = 1:numel(names)
    [x, fs, info] = load_record(names{k}, 60);
    assert(isequal(round(200*x(1:8)+offset(k)), adc(k,:)'), ...
        'Napačno dekodiranje signala %s.', info.name);
    for variant = {'baseline','improved'}
        method = variant{1};
        [beats, stages] = ligtenberg(x, fs, method);
        assert(~isempty(beats) && all(beats >= 0 & beats < numel(x)), ...
            'Preveri detekcijo na %s.', info.name);
        base = fullfile(out, [info.name '_' method]);
        save_annotations(base, beats, fs);
        fprintf('%s %s (60 s): %d utripov\n', info.name, method, numel(beats));
        plot_stages(base, info.name, method, x, fs, stages, beats);
    end
end
end

function plot_stages(base, name, method, x, fs, stages, beats)
fig = figure('Name', [name ' ' method], 'Color', 'w', 'Position', [60 60 1120 780]);
layout = tiledlayout(fig, 4, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
t = (0:numel(x)-1)/fs;
u = (0:numel(stages.energy)-1)/stages.fs;
nexttile
plot(t, x, 'Color', [0.18 0.26 0.39]); hold on
plot(beats/fs, x(beats+1), 'ro', 'MarkerSize', 8);
title([name ' | ' method ' | EKG in zaznani utripi']);
ylabel('mV'); xlim([0 10])
nexttile
plot(u, stages.filtered); xlim([0 10]); ylabel('mV'); title('Filtrirani signal');
nexttile
plot(u, stages.derivative); xlim([0 10]); title('Odvod');
nexttile
plot(u, stages.energy); hold on
stairs(stages.candidates/stages.fs, stages.thresholds, '--', 'LineWidth', 1.2);
xlim([0 10]); title('Energija in prilagodljivi prag'); xlabel('Čas [s]');
exportgraphics(layout, [base '.png'], 'Resolution', 150);
end
