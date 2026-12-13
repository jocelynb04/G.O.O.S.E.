function [comparison, candidates] = wing_planform_trade()
%WING_PLANFORM_TRADE Review the archived Anser span-and-area sizing trade.
% The CSV preserves the 30 cases from the original sizing sweep. Historical
% range and mass use that sweep's propulsion and mission assumptions.
% The 420 ft^2 case with 63.756 ft projected span represents the earlier
% nominal 64 ft OpenVSP wing. CoDR selected the 380 ft^2 / 60 ft planform.
% The selected row trades shorter span and lower historical modeled weight
% against the larger baseline wing. Other small or long-span cases also
% pass the sweep. The archive does not establish a global optimum.
% Water-takeoff and structural/CG validation require separate evidence.

candidates = readtable(fullfile(fileparts(mfilename('fullpath')), ...
    'wing_span_area_sweep.csv'));
tolFt = 1e-6;
selected = candidates.Area_ft2 == 380 & abs(candidates.Span_ft - 60) < tolFt;
baseline = candidates.Area_ft2 == 420 & abs(candidates.Span_ft - 63.7564606778717) < tolFt;
assert(nnz(selected)==1 && nnz(baseline)==1,'Anser:WingTradeCases', ...
    'The archive must contain exactly one selected and one baseline row.');

comparison = candidates([find(baseline); find(selected)], ...
    ["Area_ft2","Span_ft","AspectRatio","FuelLimitedRange_statute_mi", ...
     "WeightFor1000mi_lb","FuelFor1000mi_lb","CruiseGeneratorUnused_pct", ...
     "TipBeyondOuterMotorCenter_ft","TipBeyondFloatCenter_ft","TargetPass"]);
comparison = addvars(comparison, ["Earlier_OpenVSP";"Selected_CoDR"], ...
    65-comparison.Span_ft, 'Before',1,'NewVariableNames',{'Option','SpanMargin_ft'});

if nargout == 0
    disp(comparison)
    fprintf("The full archive contains %d cases. Range and weight reflect the historical sweep.\n",height(candidates));
end
end
