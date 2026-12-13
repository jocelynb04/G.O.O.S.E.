function [comparison, criteria, baseline] = hybrid_architecture_trade()
%HYBRID_ARCHITECTURE_TRADE Reproduce the decision matrix on CoDR slide 31.
% The slide provides the ratings and weights. The tracked frozen config
% provides the selected aircraft baseline; it does not supply rejected-case data.

options = ["Series"; "Parallel"];
criterionNames = [
    "Thrust capability"
    "Propulsion redundancy"
    "Cruise efficiency"
    "Propulsion system weight"
    "Distributed propulsion compatibility"
    "Mechanical integration"
    ];
weightsPct = [25; 20; 20; 15; 10; 10];
ratings = [
    4 3
    4 3
    3 3
    2 4
    4 4
    4 3
    ];
published = [3.50; 3.25];
[comparison, criteria] = codr_weighted_trade( ...
    options, criterionNames, weightsPct, ratings, published, "Series");

configFile = anserSizing.frozenConfig();
config = jsondecode(fileread(configFile));
prop = config.propulsion;
baseline = table(prop.n_generators, prop.n_motors, prop.battery_capacity_kwh, ...
    string(prop.engine_scaling_class), VariableNames=["GeneratorCount","MotorCount","BatteryCapacity_kWh","EngineScalingClass"]);

if nargout == 0
    disp(criteria);
    disp(comparison);
    fprintf("CoDR slide 31. Series scored higher on thrust, redundancy, and mechanical integration. Parallel scored higher on propulsion system weight.\n");
    fprintf("Selected aircraft inputs from %s\n",configFile);
    disp(baseline);
end
end
