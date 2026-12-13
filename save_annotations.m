function save_annotations(base, beats)
%SAVE_ANNOTATIONS Zapiši indekse v ASCII in pretvori .asc v WFDB MIT.
beats = beats(:);
assert(all(beats >= 0 & beats == floor(beats)) && all(diff(beats)>0), ...
    'Indeksi morajo biti nenegativna, strogo naraščajoča cela števila.');
asc = [base '.asc'];
fid = fopen(asc, 'wt');
assert(fid >= 0, 'Ne morem ustvariti %s.', asc);
fprintf(fid, '%d\n', beats);
assert(fclose(fid) == 0, 'Napaka pri zapiranju %s.', asc);

fid = fopen(asc, 'rt');
assert(fid >= 0, 'Ne morem prebrati %s.', asc);
indices = fscanf(fid, '%d');
fclose(fid);
assert(isequal(indices(:), beats), 'Napaka pri zapisu ASCII.');
dt = diff([0; indices(:)]);
% Tip Q (13) pomeni nerazvrščen utrip. Razmiki nad 1023 potrebujejo SKIP.
long = dt > 1023;
pos = (1:numel(dt))' + 3*cumsum(long);
words = zeros(numel(dt)+3*nnz(long)+1,1,'uint16'); % zadnja ničla je EOF
p = pos(long);
words(p-3) = 59*1024;
words(p-2) = floor(dt(long)/65536);
words(p-1) = mod(dt(long),65536);
dt(long) = 0;
words(pos) = 13*1024 + dt;
fid = fopen([base '.qrs'], 'wb', 'ieee-le');
assert(fid >= 0, 'Ne morem ustvariti %s.qrs.', base);
written = fwrite(fid, words, 'uint16');
status = fclose(fid);
assert(status == 0 && written == numel(words), 'Napaka pri zapisu WFDB.');
end
