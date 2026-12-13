function [comparison, criteria] = codr_weighted_trade(options, names, weightsPct, ratings, published, selected)
%CODR_WEIGHTED_TRADE Sum CoDR criterion ratings multiplied by their weight fractions.
assert(isequal(size(ratings),[numel(names),numel(options)]));
assert(numel(weightsPct)==numel(names) && all(weightsPct>0) && sum(weightsPct)==100);
assert(all(isfinite(ratings),"all"));

score = (ratings.' * (weightsPct / 100));
assert(isequal(size(score),size(published)) && all(abs(score-published)<1e-10), ...
    "Anser:CoDRScoreMismatch","The calculated ratings must reproduce the published CoDR totals.");
isSelected = options==selected;
assert(nnz(isSelected)==1 && score(isSelected)==max(score));

comparison = table(options,round(score,2),published,isSelected, ...
    VariableNames=["Option","ComputedScore","PublishedScore","Selected"]);
criteria = [table(names,weightsPct,VariableNames=["Criterion","WeightPercent"]), ...
    array2table(ratings,VariableNames=cellstr(options))];
end
