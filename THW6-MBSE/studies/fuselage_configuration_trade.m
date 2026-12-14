function [comparison, criteria, baseline] = fuselage_configuration_trade()
%FUSELAGE_CONFIGURATION_TRADE Reproduce the decision matrix on CoDR slide 29.
% The slide provides the ratings and weights. The tracked frozen config
% provides the selected aircraft baseline; it does not supply rejected-case data.

options = ["Flying boat"; "Twin pontoon"];
criterionNames = [
    "Aerodynamic efficiency"
    "Structural efficiency"
    "Hydrodynamic performance"
    "Water stability"
    "Passenger accessibility"
    "Manufacturing and maintenance"
    ];
weightsPct = [25; 20; 20; 15; 15; 5];
ratings = [
    4 2
    3 3
    3 3
    4 5
    5 2
    2 3
    ];
published = [3.65; 2.90];
[comparison, criteria] = codr_weighted_trade( ...
    options, criterionNames, weightsPct, ratings, published, "Flying boat");

configFile = anserSizing.frozenConfig();
config = jsondecode(fileread(configFile));
fuselage = config.geometry.fuselage;
baseline = table(fuselage.total_length_ft, fuselage.width_ft, fuselage.height_ft, ...
    VariableNames=["FuselageLength_ft","FuselageWidth_ft","FuselageHeight_ft"]);

if nargout == 0
    disp(criteria);
    disp(comparison);
    fprintf("CoDR slide 29. Flying boat scored higher on aerodynamic efficiency and passenger access. Twin pontoon scored higher on water stability and manufacturing.\n");
    fprintf("Selected aircraft inputs from %s\n",configFile);
    disp(baseline);
end
end
