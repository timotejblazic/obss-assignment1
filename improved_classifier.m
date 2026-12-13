function [qrs, thresholds] = improved_classifier(energy, peaks)
%IMPROVED_CLASSIFIER Lastna različica četrtega koraka pri 250 Hz.
% Vhod sta energija in seznam kandidatov. Referenčnih oznak ne potrebujemo.
fs = 250;
v = energy(peaks);
thresholds = zeros(size(peaks));
qrs = false(size(peaks));
if isempty(peaks), return; end

% 1. Mediana maksimumov v devetih sosednjih sekundah je precej manj
% občutljiva na en sam močan artefakt kot maksimum prvih dveh sekund.
% Zaradi štirih naslednjih blokov je to različica za posnete signale.
n = numel(energy);
blocks = ceil(n/fs);
padded = [energy; zeros(blocks*fs-n,1)];
maxima = max(reshape(padded,fs,blocks),[],1);
level = max(movmedian(maxima,9),1e-10);
clear padded
muQ = level(1);
muOther = 0;
for i = 1:numel(peaks)
    s = level(ceil(peaks(i)/fs));
    % Središči se morata vrniti k lokalni ravni tudi med izpadom zaznav.
    muQ = min(max(muQ,0.65*s),1.4*s);
    muOther = min(muOther,0.25*s);
    % Nižji prag pomaga šibkejšim utripom. Močne konice imajo omejen vpliv.
    thresholds(i) = muOther + 0.25*(muQ-muOther);
    if v(i) > thresholds(i)
        qrs(i) = true;
        muQ = 0.9*muQ + 0.1*min(v(i),1.6*s);
    else
        muOther = 0.9*muOther + 0.1*v(i);
    end
end

% 2. Več energijskih vrhov istega kompleksa naj da samo eno zaznavo.
idx = find(qrs);
keep = refractory_mask(peaks(idx),v(idx),round(0.20*fs));
qrs(idx(~keep)) = false;
idx = idx(keep);
if numel(idx) < 4, return; end

% 3. Pri dolgem razmiku RR še enkrat preglej zavrnjene kandidate.
% V vsaki vrzeli obnovi največ enega. Ne dodajaj utripov po urniku.
rr = diff(peaks(idx));
typical = movmedian(rr,9);
gaps = find(rr >= 1.65*typical & rr >= 0.50*fs);
for k = 1:numel(gaps)
    j = gaps(k);
    a = idx(j);
    b = idx(j+1);
    guard = max(0.26*fs,0.45*typical(j));
    inside = (a+1:b-1)';
    valid = peaks(inside)-peaks(a) >= guard & peaks(b)-peaks(inside) >= guard ...
        & v(inside) > 0.5*thresholds(inside);
    candidates = inside(valid);
    if ~isempty(candidates)
        [~,best] = max(v(candidates));
        qrs(candidates(best)) = true;
    end
end
end
