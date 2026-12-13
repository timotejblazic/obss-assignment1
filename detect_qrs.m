function [beats, info] = detect_qrs(record, outputDir)
%DETECT_QRS Obdelaj celoten zapis brez uporabe referenčnih oznak .atr.
% Primer: detect_qrs('100') ali detect_qrs('s20011').
if nargin < 2
    outputDir = fullfile(fileparts(mfilename('fullpath')), 'output', 'baseline');
end
[x, fs, info] = load_record(record);
beats = ligtenberg(x, fs);
if ~isfolder(outputDir), mkdir(outputDir); end
info.fs = fs;
info.output = fullfile(outputDir, info.name);
save_annotations(info.output, beats);
if nargout == 0
    fprintf('%s (%s, %d Hz): %d utripov. Izhod: %s.qrs\n', ...
        info.name, info.lead, fs, numel(beats), info.output);
end
end
