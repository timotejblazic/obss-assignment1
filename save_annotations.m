function save_annotations(base, beats, fs)
%SAVE_ANNOTATIONS Pretvori indekse iz .asc v .qrs in preveri zapis z WFDB.
beats = beats(:);
assert(all(isfinite(beats) & beats >= 0 & beats == floor(beats)) && all(diff(beats)>0), ...
    'Indeksi morajo biti nenegativna, strogo naraščajoča cela števila.');

% Ob napaki pri pretvorbi ohranimo prejšnji izvoz.
tmp = tempname;
mkdir(tmp);
cleanup = onCleanup(@() rmdir(tmp, 's'));
asc = fullfile(tmp, 'beats.asc');
inputFile = fullfile(tmp, 'input.txt');
if isempty(beats)
    % wrann lahko tudi prazno vrstico razume kot anotacijo. Vhod naj ima 0 bajtov.
    fid = fopen(asc, 'wb');
    assert(fid >= 0 && fclose(fid) == 0, 'Napaka pri ustvarjanju %s.', asc);
    copyfile(asc, inputFile);
else
    writematrix(beats, asc, 'FileType', 'text');
    indices = readlines(asc, 'EmptyLineRule', 'skip');
    % Pri relativnem času wrann uporabi indeks iz drugega stolpca.
    writelines("    0:00.000 " + indices + " Q 0 0 0", inputFile);
end

% Q označuje nerazvrščen utrip. Glava poda izvorno frekvenco zapisa.
writelines("beats 0 " + fs + " 0", fullfile(tmp, 'beats.hea'));
cmd = 'wrann -r beats -a qrs < input.txt && rdann -r beats -a qrs -e > check.txt';
if ispc
    cmd = sprintf('cd /d "%s" && set "WFDB=." && %s', tmp, cmd);
else
    cmd = sprintf('cd "%s" && export WFDB=. && %s', tmp, cmd);
end
[status, msg] = system(cmd);
assert(status == 0, 'Preveri wrann in rdann v PATH. WFDB (%s): %s', base, msg);

output = fileread(fullfile(tmp, 'check.txt'));
if isempty(beats)
    assert(isempty(output), 'WFDB je za prazen seznam vrnil anotacije za %s.', base);
else
    data = textscan(output, '%*s %f %s %*d %*d %*d');
    assert(isequal(data{1}(:), beats) && all(strcmp(data{2}, 'Q')), ...
        'WFDB je vrnil drugačne indekse ali oznake za %s.', base);
end
movefile(asc, [base '.asc']);
movefile(fullfile(tmp, 'beats.qrs'), [base '.qrs']);
end
