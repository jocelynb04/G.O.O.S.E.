function [comparison, criteria, baseline] = propulsor_layout_trade()
%PROPULSOR_LAYOUT_TRADE Reproduce the decision matrix on CoDR slide 30.
% The slide provides the ratings and weights. The tracked frozen config
% provides the selected aircraft baseline; it does not supply rejected-case data.

options = ["Multi-engine"; "Distributed"];
criterionNames = [
    "Low-speed lift"
    "Propulsion redundancy"
    "Cruise efficiency"
    "Propulsion system weight"
    "Thrust capability"
    "Noise reduction"
    "Manufacturing and maintenance"
    ];
weightsPct = [25; 20; 15; 15; 10; 10; 5];
ratings = [
    3 5
    3 4
    4 3
    4 3
    3 3
    3 4
    4 2
    ];
published = [3.35; 3.75];
[comparison, criteria] = codr_weighted_trade( ...
    options, criterionNames, weightsPct, ratings, published, "Distributed");

configFile = anserSizing.frozenConfig();
config = jsondecode(fileread(configFile));
prop = config.propulsion;
baseline = table(prop.n_motors, string(prop.motor_drive.reference_model), ...
    VariableNames=["MotorCount","MotorDriveReference"]);

if nargout == 0
    disp(criteria);
    disp(comparison);
    fprintf("CoDR slide 30. Distributed propulsion scored higher on low-speed lift, redundancy, and noise. Multi-engine scored higher on cruise efficiency, system weight, and manufacturing.\n");
    fprintf("Selected aircraft inputs from %s\n",configFile);
    disp(baseline);
end
end
