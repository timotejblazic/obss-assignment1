function [beats, stages] = ligtenberg(x, fs, variant)
%LIGTENBERG Enokanalni detektor po Ligtenbergu in Kuntu (1983), razdelek II.
% Vhod je odvod v mV. Izhod so indeksi WFDB (od 0) pri izvorni frekvenci.
% Neobvezni izhod stages vsebuje vmesne rezultate pri 250 Hz.
if nargin < 3, variant = 'baseline'; end
variant = validatestring(variant, {'baseline','improved'});
improved = strcmp(variant, 'improved');
originalLength = numel(x);
x = resample_signal(x, fs);

% 1. Odstranjevanje šuma in nihanja osnovne linije.
filtered = noise_filter(x);

% 2. Pettočkovni odvod.
derivative = differentiate(filtered);

% 3. Zbiranje energije odvoda.
energy = energy_collector(derivative);

% 4. Izbira lokalnih maksimumov in razvrščanje v QRS ali ne-QRS.
peaks = find_candidates(energy);
if improved
    [qrs, thresholds] = improved_classifier(energy, peaks);
else
    [qrs, thresholds] = baseline_classifier(energy, peaks);
end

% 5. Natančnejša določitev položaja utripa.
centres = peaks(qrs);
locations = minimax_search(derivative, centres);
samples = round((locations - 1) * (fs / 250));  % Indeksi WFDB od 0 naprej.
if improved
    % Interpolacija lahko razmik med utripoma znova skrajša pod 200 ms.
    keep = refractory_mask(samples, energy(centres), round(0.20 * fs));
    accepted = find(qrs);
    qrs(accepted(~keep)) = false;
    samples = samples(keep);
end
beats = unique(samples);
beats = beats(beats >= 0 & beats < originalLength);

if nargout > 1
    stages = struct('fs', 250, 'filtered', filtered, 'derivative', derivative, ...
        'energy', energy, 'candidates', peaks - 1, 'thresholds', thresholds, ...
        'accepted', qrs);
end
end

function x = resample_signal(x, fs)
% Vsa okna detektorja so podana v vzorcih pri 250 Hz.
x = double(x(:));
assert(ismember(fs, [250 360]) && numel(x) >= 2*fs && all(isfinite(x)), ...
    'Potrebujem vsaj dve sekundi signala pri 250 ali 360 Hz.');
if fs == 250, return; end
last = numel(x) - 1;
grid = (0:floor(last * 250 / fs))';
x = interp1((0:last)', x, grid * (fs / 250), 'linear', x(end));
end

function filtered = noise_filter(x)
% Enačba (1). Razlika dveh kaskad vzročnih drsečih povprečij.
K = 5;
L = 200;
history = 2 * (L - 1);
delay = K - 1;
% Na robovih ponovimo krajna vzorca in izravnamo zakasnitev kratke veje.
padded = [repmat(x(1), history, 1); x; repmat(x(end), delay, 1)];
filtered = cascade(padded, K) - cascade(padded, L);
filtered = filtered(history + delay + 1:end);
end

function y = cascade(x, width)
window = [width-1 0];
y = movmean(movmean(x, window), window);
end

function derivative = differentiate(filtered)
% Enačba (3). Na robovih ni dovolj vzorcev za centriran odvod.
derivative = conv(filtered, [1; 2; 0; -2; -1] / 3, 'same');
derivative([1 2 end-1 end]) = 0;
end

function energy = energy_collector(derivative)
% Enačbi (4) in (5). Centrirana vsota kvadratov v 15 vzorcih.
energy = max(movsum(derivative.^2, 15), 0);
end

function peaks = find_candidates(energy)
% V drsečem oknu +/-7 izberemo lokalni maksimum. Na platoju vzamemo prvega.
isMaximum = energy == movmax(energy, 15);
isRising = energy > [0; energy(1:end-1)];
peaks = find(isMaximum & isRising);
end

function [qrs, thresholds] = baseline_classifier(energy, peaks)
% Začetni središči sta maksimum in minimum energije v prvih dveh sekundah.
initial = energy(1:500);
muQ = max(initial);
muOther = min(initial);
qrs = false(size(peaks));
thresholds = zeros(size(peaks));

for i = 1:numel(peaks)
    value = energy(peaks(i));
    thresholds(i) = (muQ + muOther) / 2;
    % Enačbi (6a,b). Posodobimo le središče bližjega razreda.
    if abs(value - muQ) < abs(value - muOther)
        qrs(i) = true;
        muQ = 0.9*muQ + 0.1*value;
    else
        muOther = 0.9*muOther + 0.1*value;
    end
end
end

function locations = minimax_search(d, centres)
% Najbližji prehod odvoda skozi ničlo je lahko pozitiven ali negativen vrh.
% Če prehoda v okolici +/-10 vzorcev ni, ohranimo energijski vrh.
locations = double(centres(:));
for i = 1:numel(centres)
    c = centres(i);
    j = max(1, c-10):min(numel(d)-1, c+9);
    crossing = (d(j) > 0 & d(j+1) <= 0) | (d(j) < 0 & d(j+1) >= 0);
    j = j(crossing);
    if isempty(j), continue; end

    % Linearna interpolacija ničle med dvema sosednjima vzorcema.
    j = j(:);
    zerosAt = j + d(j) ./ (d(j) - d(j+1));
    [~, nearest] = min(abs(zerosAt - c));
    locations(i) = zerosAt(nearest);
end
end
