function result = psc_best_climb_rate(model, weightLb, isaAltitudeFt, options)
%PSC_BEST_CLIMB_RATE Steady excess-power screen for the current clean polar.
% Altitude is ISA-equivalent density altitude. No control or thermal limits
% are implied. Supply a known minimum-control speed when one is available.
arguments
    model (1,1) struct
    weightLb (1,1) double {mustBeFinite,mustBePositive}
    isaAltitudeFt (1,1) double {mustBeFinite}
    options.FailedGenerators (1,1) double {mustBeInteger,mustBeNonnegative} = 0
    options.FailedMotors (1,1) double {mustBeInteger,mustBeNonnegative} = 0
    options.FailedPropellerDragCD0 (1,1) double {mustBeFinite,mustBeNonnegative} = 0
    options.BatteryBusKW (1,1) double {mustBeFinite,mustBeNonnegative} = 0
    options.MinimumKTAS (1,1) double {mustBeFinite,mustBeNonnegative} = 0
    options.MaximumKTAS (1,1) double {mustBePositive} = Inf
end

state = get_state(isaAltitudeFt);
con = struct('config',"clean",'propeller_stopped',false);
polar = model.aero.get_config_polar(state,con);
cd0 = polar.CD0 + options.FailedPropellerDragCD0;
assert(cd0 > 0 && polar.K1 > 0 && polar.CL_climb > 0, ...
    'PSC:ClimbPolar','The climb polar and lift limit must be positive.');

% Minimize CD/CL^(3/2) for the parabolic polar at constant propeller efficiency.
minPowerCL = (polar.K2 + sqrt(polar.K2^2 + 12*polar.K1*cd0)) / (2*polar.K1);
speedScale = sqrt(2*weightLb / (state.rho*model.geom.S_ref)) * 3600/6076.11549;
liftLimitKTAS = speedScale/sqrt(polar.CL_climb);
minKTAS = max(options.MinimumKTAS,liftLimitKTAS);
assert(minKTAS <= options.MaximumKTAS,'PSC:ClimbSpeedEnvelope', ...
    'No climb speed satisfies the supplied speed envelope and lift margin.');
vy = min(max(speedScale/sqrt(minPowerCL),minKTAS),options.MaximumKTAS);

level = psc_climb_screen(model,weightLb,isaAltitudeFt,vy,0, ...
    options.FailedGenerators,options.FailedMotors, ...
    FailedPropellerDragCD0=options.FailedPropellerDragCD0);
prop = model.prop;
batteryKW = min(options.BatteryBusKW,prop.battery_discharge_bus_limit_kw());
availableHP = min(level.continuous_motor_hp,prop.available_shaft_hp( ...
    level.generator_bus_kw+batteryKW,model.mission_assumptions.accessory_kw));
rate = 60*550*prop.eta_p_climb*(availableHP-level.required_shaft_hp)/weightLb;
batteryUsedKW = max(0,prop.motor_bus_kw(availableHP) + ...
    model.mission_assumptions.accessory_kw - level.generator_bus_kw);
result = struct('best_rate_fpm',rate,'best_rate_ktas',vy,'minimum_ktas',minKTAS, ...
    'available_shaft_hp',availableHP,'level_shaft_hp',level.required_shaft_hp, ...
    'generator_bus_kw',level.generator_bus_kw,'battery_bus_kw',batteryUsedKW, ...
    'control_limits_verified',false,'thermal_limits_verified',false);
end
