function test_improved()
%TEST_IMPROVED Preizkusi lastnih pravil brez spreminjanja izvozov.
assert(isempty(ligtenberg(zeros(1000,1),250,'improved')));
keep = refractory_mask([10;35;85;100],[1;3;2;1],50);
assert(isequal(keep,[false;true;true;false]),'Napačna izbira bližnjih vrhov.');

% Ena izredna konica ne sme preprečiti nadaljnjih zaznav.
energy = zeros(250*15,1);
p = (125:250:numel(energy))';
energy(p) = 1;
energy(p(6)) = 1000;
assert(all(improved_classifier(energy,p)),'Po konici so izpadle zaznave.');

% Kandidat pod primarnim pragom je sprejet le ob dovolj dolgem RR.
energy(p) = 1;
energy(p(8)) = 0.18;
[q,threshold] = improved_classifier(energy,p);
assert(threshold(8)>0.18 && all(q),'Ponovno iskanje ni obnovilo šibkega vrha.');
energy(p(8)) = 0.02;
q = improved_classifier(energy,p);
assert(~q(8) && nnz(q)==numel(p)-1,'V vrzel je bila dodana lažna zaznava.');

% Preveri še dejanski vhod pri obeh frekvencah. Kratki odseki niso del CSV.
for record = ["102","s30751"]
    [x,fs,info] = load_record(record,60);
    beats = ligtenberg(x,fs,'improved');
    assert(~isempty(beats) && all(beats>=0 & beats<numel(x)) && ...
        all(diff(beats)>=round(0.20*fs)),'Napačni indeksi za %s.',info.name);
    ref = read_beats([info.base '.atr']);
    s = evaluate_qrs(ref(ref<numel(x)),beats,fs);
    fprintf('Preizkus %s (60 s): TP=%d FP=%d FN=%d\n',info.name,s.TP,s.FP,s.FN);
end
end
