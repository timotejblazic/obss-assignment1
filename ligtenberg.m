function [beats, stages] = ligtenberg(x, fs, variant)
%LIGTENBERG Enokanalni detektor po Ligtenbergu in Kuntu (1983), razdelek II.
% Vhod je odvod v mV. Izhod so indeksi WFDB (od 0) pri izvorni frekvenci.
if nargin < 3, variant = 'baseline'; end
variant = validatestring(variant, {'baseline','improved'});
x = double(x(:));
assert(ismember(fs,[250 360]) && numel(x) >= 2*fs && all(isfinite(x)), ...
    'Potrebujem vsaj dve sekundi signala pri 250 ali 360 Hz.');
originalLength = numel(x);
% Ohranimo časovno skalo parametrov članka tudi za MIT-BIH.
if fs ~= 250
    grid = (0:floor((originalLength-1)*250/fs))';
    x = interp1((0:originalLength-1)', x, grid*(fs/250), 'linear', x(end));
end

% 1. Enačba (1). Dve vzročni kaskadi drsečih povprečij.
% Pred začetkom ponovimo prvi vzorec. Za vrhove kompenziramo zakasnitev
% kratke veje K-1, dolga veja ocenjuje počasno spremembo osnovne linije.
K = 5;
L = 200;
padded = [repmat(x(1),2*(L-1),1); x; repmat(x(end),K-1,1)];
y = cascade(padded,K) - cascade(padded,L);
y = y(2*(L-1)+K:end);
clear padded

% 2. Enačba (3). Centriran pettočkovni odvod brez dodatnega zamika.
d = conv(y, [1;2;0;-2;-1]/3, 'same');
d([1 2 end-1 end]) = 0;

% 3. Enačbi (4) in (5). Centrirana vsota kvadratov v 15 vzorcih.
energy = movsum(d.^2,15);
energy = max(energy,0);

% 4. Maksimum v oknu +/-7. Ob enakih sosednjih vrhovih vzemi prvega.
peaks = find(energy == movmax(energy,15) & energy > [0; energy(1:end-1)]);
if strcmp(variant,'improved')
    [qrs,thresholds] = improved_classifier(energy,peaks);
else
    values = energy(peaks);
    muQ = max(energy(1:500));
    muOther = min(energy(1:500));
    qrs = false(size(peaks));
    if nargout > 1, thresholds = zeros(size(peaks)); end
    for i = 1:numel(peaks)
        v = values(i);
        if nargout > 1, thresholds(i) = (muQ+muOther)/2; end
        % Enačbi (6a,b). Posodobi se le središče bližjega razreda.
        if abs(v-muQ) < abs(v-muOther)
            qrs(i) = true;
            muQ = 0.9*muQ + 0.1*v;
        else
            muOther = 0.9*muOther + 0.1*v;
        end
    end
end

% 5. Minimax. Poišči najbližji prehod odvoda skozi ničlo, ne glede
% na polariteto. Tako je lahko referenčna točka tudi negativni vrh.
centres = peaks(qrs);
locations = double(centres);
for i = 1:numel(centres)
    c = centres(i);
    j = max(1,c-10):min(numel(d)-1,c+9);
    crossing = (d(j)>0 & d(j+1)<=0) | (d(j)<0 & d(j+1)>=0);
    j = j(crossing);
    if ~isempty(j)
        % Linearna interpolacija ničle med dvema sosednjima vzorcema.
        z = j(:) + d(j(:))./(d(j(:))-d(j(:)+1));
        [~,nearest] = min(abs(z-c));
        locations(i) = z(nearest);
    end % Če ni prehoda, ohranimo središče energijskega vrha.
end
samples = round((locations(:)-1)*(fs/250));
if strcmp(variant,'improved')
    % Interpolacija ničle lahko razmik znova skrajša pod 200 ms.
    accepted = find(qrs);
    keep = refractory_mask(samples,energy(centres),round(0.2*fs));
    qrs(accepted(~keep)) = false;
    samples = samples(keep);
end
beats = unique(samples);
beats = beats(beats >= 0 & beats < originalLength);

if nargout > 1
    stages = struct('fs',250, 'filtered',y, 'derivative',d, 'energy',energy, ...
        'candidates',peaks-1, 'thresholds',thresholds, 'accepted',qrs);
end
end

function y = cascade(x, width)
y = movmean(movmean(x,[width-1 0]),[width-1 0]);
end
