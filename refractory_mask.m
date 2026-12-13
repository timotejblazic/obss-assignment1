function keep = refractory_mask(samples, strength, minGap)
%REFRACTORY_MASK Pri premajhnem razmiku obdrži močnejši vrh, ob izenačenju prvega.
keep = false(size(samples));
last = 0;
for k = 1:numel(samples)
    if last == 0 || samples(k)-samples(last) >= minGap
        keep(k) = true;
        last = k;
    elseif strength(k) > strength(last)
        keep(last) = false;
        keep(k) = true;
        last = k;
    end
end
end
