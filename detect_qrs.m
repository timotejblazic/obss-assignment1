function [beats, info] = detect_qrs(record, outputDir, variant)
%DETECT_QRS Obdelaj celoten zapis brez uporabe referenčnih oznak .atr.
% Primer: detect_qrs('100') ali detect_qrs('s20011').
if nargin < 3, variant = 'baseline'; end
variant = validatestring(variant, {'baseline','improved'});
if nargin < 2 || isempty(outputDir)
    outputDir = fullfile(fileparts(mfilename('fullpath')), 'output', variant);
end
[x, fs, info] = load_record(record);
beats = ligtenberg(x, fs, variant);
if strcmp(variant, 'improved')
    assert(all(diff(beats) >= round(0.20*fs)), ...
        'Prekratek razmik med zaznavami v %s.', info.name);
end
if ~isfolder(outputDir), mkdir(outputDir); end
info.fs = fs;
info.output = fullfile(outputDir, info.name);
save_annotations(info.output, beats);
saved = read_beats([info.output '.qrs']);
assert(isequal(saved(:), beats(:)), 'Pretvorba %s.qrs ni uspela.', info.name);
if nargout == 0
    fprintf('%s (%s, %d Hz): %d utripov. Izhod: %s.qrs\n', ...
        info.name, info.lead, fs, numel(beats), info.output);
end
end
