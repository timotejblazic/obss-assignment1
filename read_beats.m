function beats = read_beats(path)
%READ_BEATS Vrni samo oznake utripov WFDB kot indekse od 0 naprej.
% Podpira datoteke .atr in .qrs v binarni obliki MIT.
fid = fopen(path, 'rb', 'ieee-le');
assert(fid >= 0, 'Ne morem odpreti %s.', path);
closer = onCleanup(@() fclose(fid));
words = fread(fid, Inf, 'uint16');
codes = floor(words/1024);
delta = mod(words,1024);
isBeat = false(64,1);
isBeat(1+[1:13 25 30 31 34 35 38 41]) = true; % WFDB isqrs
beats = zeros(size(words));
t = 0;
k = 0;
i = 1;
while i <= numel(words) && words(i) ~= 0
    code = codes(i);
    v = delta(i);
    i = i+1;
    if code == 59                   % SKIP, najprej zgornjih 16 bitov
        high = words(i);
        if high >= 32768, high = high-65536; end
        t = t + high*65536 + words(i+1);
        i = i+2;
    elseif code == 63               % AUX ima dolžino v bajtih
        i = i + ceil(v/2);
    elseif code < 59                % NUM, SUB in CHN ne premaknejo časa
        t = t+v;
        if isBeat(code+1)
            k = k+1;
            beats(k) = t;
        end
    end
end
assert(i <= numel(words), 'Manjka zaključek anotacij v %s.', path);
beats = beats(1:k);
end
