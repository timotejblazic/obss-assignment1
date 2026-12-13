function [x, fs, info] = load_record(record, seconds)
%LOAD_RECORD Preberi prvi odvod iz lokalnega zapisa WFDB 212 v milivoltih.
% Ime brez poti (100 ali s20011) ali pot do zapisa brez končnice.
if nargin < 2, seconds = Inf; end
validateattributes(seconds, {'numeric'}, {'scalar','real','positive'});
[folder, name] = fileparts(char(string(record)));
if isempty(folder)
    root = fileparts(mfilename('fullpath'));
    if startsWith(name, 's')
        folder = fullfile(root, 'long-term-st');
    else
        folder = fullfile(root, 'mit-bih-arrhythmia');
    end
end
base = fullfile(folder, name);
lines = splitlines(string(fileread([base '.hea'])));
head = split(strtrim(lines(1)));
lead = split(strtrim(lines(2)));
nch = str2double(head(2));
fs = str2double(head(3));
total = str2double(head(4));
assert(ismember(nch, [2 3]) && ismember(fs, [250 360]) && lead(2) == "212", ...
    'Pričakovan je zapis 212 z 2 ali 3 kanali pri 250 ali 360 Hz.');
gain = sscanf(char(lead(3)), '%f', 1);
zero = str2double(lead(5));
n = min(total, floor(seconds * fs));
info = struct('name', name, 'base', base, 'lead', char(lead(end)), ...
    'samples', n, 'total', total, 'channels', nch);

% Vsaki trije bajti vsebujejo dva zaporedna 12-bitna vzorca.
% Sodo število okvirjev ohrani poravnavo tudi pri treh kanalih.
fid = fopen(fullfile(folder, char(lead(1))), 'rb');
assert(fid >= 0, 'Ne morem odpreti signala %s.', name);
closer = onCleanup(@() fclose(fid));
x = zeros(n,1);
block = 500000;
for a = 1:block:n
    b = min(a+block-1, n);
    count = b-a+1;
    bytes = fread(fid, [3, ceil(count*nch/2)], '*uint8');
    assert(numel(bytes) == 3*ceil(count*nch/2), 'Nepopolna datoteka %s.dat.', name);
    if nch == 2
        x(a:b) = double(bytes(1,:)) + 256*double(bitand(bytes(2,:),15));
    else
        % Pri treh kanalih je prvi odvod izmenično prvi in drugi v paru.
        x(a:2:b) = double(bytes(1,1:3:end)) + 256*double(bitand(bytes(2,1:3:end),15));
        j = 2:3:(3*floor(count/2));
        x(a+1:2:b) = double(bytes(3,j)) + 16*double(bitand(bytes(2,j),240));
    end
end
neg = x >= 2048;
x(neg) = x(neg) - 4096;
assert(x(1) == str2double(lead(6)), 'Nepravilen začetni vzorec %s.', name);
if n == total
    assert(mod(sum(x)-str2double(lead(7)),65536) == 0, ...
        'Napačna kontrolna vsota prvega odvoda %s.', name);
end
x = (x-zero)/gain;
end
