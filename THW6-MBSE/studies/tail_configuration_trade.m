function [comparison, criteria, baseline] = tail_configuration_trade()
%TAIL_CONFIGURATION_TRADE Reproduce the decision matrix on CoDR slide 28.
% The slide provides the ratings and weights. The tracked frozen config
% provides the selected aircraft baseline; it does not supply rejected-case data.

options = ["Conventional"; "Cruciform"; "T-tail"; "V-tail"];
criterionNames = [
    "Stability and control"
    "Water spray clearance"
    "Structural efficiency"
    "Aerodynamics"
    "Manufacturing and maintenance"
    ];
weightsPct = [30; 25; 25; 15; 5];
ratings = [
    4 4 3 2
    2 4 5 3
    5 4 2 3
    3 3 4 4
    5 3 2 3
    ];
published = [3.65; 3.80; 3.35; 2.85];
[comparison, criteria] = codr_weighted_trade( ...
    options, criterionNames, weightsPct, ratings, published, "Cruciform");

configFile = anserSizing.frozenConfig();
config = jsondecode(fileread(configFile));
tail = config.geometry.cruciform_tail;
horizontal = config.geometry.horizontal_tail;
baseline = table(tail.mount_height_above_fin_root_ft, horizontal.area_ft2, ...
    horizontal.projected_span_ft, VariableNames=["MountAboveFinRoot_ft","HorizontalArea_ft2","HorizontalSpan_ft"]);

if nargout == 0
    disp(criteria);
    disp(comparison);
    fprintf("CoDR slide 28. Cruciform matched conventional on stability and control and scored higher on spray clearance. It scored below conventional on structure and manufacturing.\n");
    fprintf("Selected aircraft inputs from %s\n",configFile);
    disp(baseline);
end
end
