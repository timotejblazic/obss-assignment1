function quick_test
%QUICK_TEST Preveri vhod, izhod in primerjavo na kratkih odsekih obeh zbirk.
root = fileparts(mfilename('fullpath'));
out = fullfile(root,'output','preview');
if ~isfolder(out), mkdir(out); end

% Par znotraj meje in dodatna zaznava istega utripa.
s = evaluate_qrs([100;300;500],[137;138;338;500],250);
assert(s.TP == 2 && s.FP == 2 && s.FN == 1, 'Napaka pri ujemanju utripov.');
assert(isempty(ligtenberg(zeros(1000,1),250)), 'Zaznava v ravnem signalu.');
% Preveri tudi začetek pri 0, največji kratek razmik in dva dolga razmika.
base = tempname(out);
sample = [0;1023;2047;72047];
save_annotations(base,sample);
assert(isequal(sample,read_beats([base '.qrs'])), 'Napaka zapisa SKIP.');
delete([base '.asc'],[base '.qrs']);

names = {'100','s20011','s30751'};
first = [77 370 662; 208 448 680; 48 228 408];
counts = [2273 100053 106064];
adc = [995 995 995 995 995 995 995 995; ...
       55 55 55 56 57 61 65 67; ...
       21 25 29 30 31 31 31 31];
offset = [1024 0 0];
for k = 1:numel(names)
    [x,fs,info] = load_record(names{k},60);
    assert(isequal(round(200*x(1:8)+offset(k)),adc(k,:)'), ...
        'Napačno dekodiranje signala %s.',info.name);
    [beats,stages] = ligtenberg(x,fs);
    assert(~isempty(beats) && all(beats>=0 & beats<numel(x)), ...
        'Preveri detekcijo na %s.',info.name);
    base = fullfile(out,info.name);
    save_annotations(base,beats);
    det = read_beats([base '.qrs']);
    assert(isequal(det,beats),'Neuspešna pretvorba %s.qrs.',info.name);
    ref = read_beats([info.base '.atr']);
    assert(numel(ref)==counts(k) && isequal(ref(1:3),first(k,:)'), ...
        'Nepričakovane referenčne oznake na %s.',info.name);
    ref = ref(ref<numel(x));
    [s,hitRef,hitDet] = evaluate_qrs(ref,det,fs);
    fprintf('%s (60 s, %d Hz, %s): TP=%d FP=%d FN=%d Se=%.2f%% +P=%.2f%%\n', ...
        info.name,fs,info.lead,s.TP,s.FP,s.FN,s.Se,s.Pplus);
    plot_stages(base,info.name,x,fs,stages,ref,det,hitRef,hitDet);
end
fprintf('Preizkusi so uspeli. Grafi in kratki izseki so v %s\n',out);
end

function plot_stages(base,name,x,fs,stages,ref,det,hitRef,hitDet)
fig = figure('Name',name,'Color','w','Position',[60 60 1120 780]);
layout = tiledlayout(fig,4,1,'TileSpacing','compact','Padding','compact');
t = (0:numel(x)-1)/fs;
u = (0:numel(stages.energy)-1)/stages.fs;
nexttile
plot(t,x,'Color',[0.18 0.26 0.39]); hold on
plot(det(hitDet)/fs,x(det(hitDet)+1),'go','MarkerSize',7,'LineWidth',1.4);
plot(det(~hitDet)/fs,x(det(~hitDet)+1),'rx','MarkerSize',9,'LineWidth',1.4);
plot(ref(~hitRef)/fs,x(ref(~hitRef)+1),'ms','MarkerSize',8,'LineWidth',1.4);
xline(ref/fs,':','Color',[0.35 0.35 0.35],'HandleVisibility','off');
title([name '   |   EKG in referenčne oznake (navpične črte)']);
ylabel('mV'); xlim([0 10])
legend('EKG','TP','FP','FN','Location','northeast','Orientation','horizontal');
nexttile
plot(u,stages.filtered); xlim([0 10]); ylabel('mV'); title('Filtrirani signal');
nexttile
plot(u,stages.derivative); xlim([0 10]); title('Odvod');
nexttile
plot(u,stages.energy); hold on
stairs(stages.candidates/stages.fs,stages.thresholds,'--','LineWidth',1.2);
xlim([0 10]); title('Energija in prilagodljivi prag'); xlabel('Čas [s]');
exportgraphics(layout,[base '.png'],'Resolution',150);
end
