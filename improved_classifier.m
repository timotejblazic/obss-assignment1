function [qrs, thresholds] = improved_classifier(energy, peaks)
%IMPROVED_CLASSIFIER Izboljšani četrti korak za posnete signale pri 250 Hz.
% qrs je logična maska kandidatov, thresholds so pragovi pred ponovnim iskanjem.
fs = 250;
if isempty(peaks)
    qrs = false(size(peaks));
    thresholds = zeros(size(peaks));
    return
end

values = energy(peaks);
level = local_energy_level(energy, fs);
[qrs, thresholds] = classify_peaks(peaks, values, level, fs);

% Med bližnjimi vrhovi istega kompleksa ohranimo močnejšega.
accepted = find(qrs);
keep = refractory_mask(peaks(accepted), values(accepted), round(0.20 * fs));
qrs(accepted(~keep)) = false;

% Pri dolgih razmikih RR ponovno preverimo zavrnjene kandidate.
qrs = search_back(qrs, peaks, values, thresholds, fs);
end

function level = local_energy_level(energy, fs)
% Mediana sekundnih maksimumov omeji vpliv posameznih artefaktov.
% Okno zajame trenutno sekundo ter do štiri prejšnje in naslednje sekunde.
blocks = ceil(numel(energy) / fs);
padded = [energy; zeros(blocks * fs - numel(energy), 1)];
maxima = max(reshape(padded, fs, blocks), [], 1);
level = max(movmedian(maxima, 9), 1e-10);
end

function [qrs, thresholds] = classify_peaks(peaks, values, level, fs)
qrs = false(size(peaks));
thresholds = zeros(size(peaks));
muQ = level(1);
muOther = 0;
for i = 1:numel(peaks)
    % Omejitve vrnejo središči k lokalni ravni tudi po izpadu zaznav.
    s = level(ceil(peaks(i) / fs));
    muQ = min(max(muQ, 0.65*s), 1.4*s);
    muOther = min(muOther, 0.25*s);

    % Nižji prag pomaga šibkejšim utripom. Močne konice imajo omejen vpliv.
    thresholds(i) = muOther + 0.25*(muQ - muOther);
    if values(i) > thresholds(i)
        qrs(i) = true;
        muQ = 0.9*muQ + 0.1*min(values(i), 1.6*s);
    else
        muOther = 0.9*muOther + 0.1*values(i);
    end
end
end

function qrs = search_back(qrs, peaks, values, thresholds, fs)
accepted = find(qrs);
if numel(accepted) < 4, return; end

rr = diff(peaks(accepted));
typical = movmedian(rr, 9);
gaps = find(rr >= 1.65*typical & rr >= 0.50*fs);
for k = 1:numel(gaps)
    j = gaps(k);
    left = accepted(j);
    right = accepted(j+1);
    guard = max(0.26*fs, 0.45*typical(j));
    inside = (left+1:right-1)';
    valid = peaks(inside) - peaks(left) >= guard ...
          & peaks(right) - peaks(inside) >= guard ...
          & values(inside) > 0.5*thresholds(inside);

    % V vsaki vrzeli obnovimo največ enega, najmočnejšega kandidata.
    candidates = inside(valid);
    if ~isempty(candidates)
        [~, best] = max(values(candidates));
        qrs(candidates(best)) = true;
    end
end
end
