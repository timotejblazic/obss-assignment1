function [stats, matchedRef, matchedDet] = evaluate_qrs(reference, detected, fs)
%EVALUATE_QRS Časovno ujemanje ena proti ena od začetka zapisa (±150 ms).
ref = reference(:);
det = detected(:);
assert(issorted(ref) && issorted(det), 'Indeksi morajo biti urejeni.');
tol = floor(0.150*fs);
matchedRef = false(size(ref));
matchedDet = false(size(det));
i = 1;
j = 1;
while i <= numel(ref) && j <= numel(det)
    diffSamples = det(j)-ref(i);
    if diffSamples < -tol
        j = j+1;              % prehitra zaznava, FP
    elseif diffSamples > tol
        i = i+1;              % izpuščen referenčni utrip, FN
    else
        matchedRef(i) = true;
        matchedDet(j) = true;
        i = i+1;
        j = j+1;
    end
end
tp = nnz(matchedRef);
stats = struct('TP',tp, 'FP',numel(det)-tp, 'FN',numel(ref)-tp, ...
    'Se',100*tp/numel(ref), 'Pplus',100*tp/numel(det));
end
