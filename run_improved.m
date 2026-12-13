function run_improved(dataset)
%RUN_IMPROVED Bližnjica za izvoz zaznav samo izboljšanega detektorja.
if nargin < 1, dataset = 'all'; end
run_all(dataset, 'improved');
end
