function result = psc_cruise_acceleration(weightLb,model,index,startKTAS,startSOC,availableDistanceNM,usableFuelLb,options)
%PSC_CRUISE_ACCELERATION Integrate a level dash through the existing drag polar.
% The fixed-weight, no-wind screen uses the specified cruise condition and
% its generator and battery limits. It ends at target speed.
arguments
    weightLb (1,1) double {mustBeFinite,mustBePositive}
    model (1,1) struct
    index (1,1) double {mustBeInteger,mustBePositive}
    startKTAS (1,1) double {mustBeFinite,mustBePositive}
    startSOC (1,1) double {mustBeFinite}
    availableDistanceNM (1,1) double {mustBeNonnegative}
    usableFuelLb (1,1) double {mustBeNonnegative}
    options.IntegrationPoints (1,1) double {mustBeInteger,mustBeGreaterThanOrEqual(options.IntegrationPoints,2)} = 121
end

condition = get_con(index,model.cons);
assert(isfinite(condition.ktas) && condition.ktas > 0,'PSC:AccelerationSpeed','Invalid cruise target.');
prop = model.prop;
assert(startSOC >= prop.battery_min_soc && startSOC <= prop.battery_max_soc, ...
    'PSC:AccelerationSOC','Initial SOC must be within the allowable battery range.');
model.cons(index).method = "drag_based";
% If the cruise schedule already reaches the threshold, screen that speed.
speeds = linspace(startKTAS,max(startKTAS,condition.ktas),options.IntegrationPoints);
velocity = speeds * (6076.115/3600);
excessPower = zeros(size(velocity));
liftOK = false(size(velocity));
state = get_state(condition.alt);
maxCL = model.aero.get_CLmax(state,struct('config',"clean"));
for k = 1:numel(speeds)
    model.cons(index).ktas = speeds(k);
    [~,point] = constraint_cruise_speed(weightLb/model.geom.S_ref,model,index);
    availableHP = point.kP*prop.P_SL;
    levelHP = weightLb*point.required_shaft_hp_per_lbf_to;
    excessPower(k) = (availableHP-levelHP)*550*point.eta_p;
    liftOK(k) = point.CL <= maxCL;
end

generatorKW = prop.generator_available_bus_kw(condition.alt,double(condition.oei));
demandKW = prop.motor_bus_kw(availableHP)+model.mission_assumptions.accessory_kw;
batteryKW = max(0,demandKW-generatorKW);
seconds = Inf;
distanceNM = Inf;
energyKWh = Inf;
fuelLb = Inf;
endSOC = NaN;
if all(liftOK) && all(excessPower > 0)
    timeBySpeed = (weightLb/32.174)*velocity./excessPower;
    seconds = trapz(velocity,timeBySpeed);
    distanceNM = trapz(velocity,velocity.*timeBySpeed)/6076.115;
    energyKWh = batteryKW*(seconds/3600)/prop.eta_battery_discharge;
    retainedKWh = prop.battery_capacity_kwh*model.mission_assumptions.capacity_retention;
    endSOC = startSOC-energyKWh/retainedKWh;
    fuelRate = prop.generator_fuel_lb_per_hr(min(demandKW,generatorKW), ...
        condition.alt,prop.n_generators-double(condition.oei));
    fuelLb = fuelRate*seconds/3600;
elseif startKTAS >= condition.ktas && all(liftOK) && all(excessPower >= 0)
    seconds = 0;
    distanceNM = 0;
    energyKWh = 0;
    fuelLb = 0;
    endSOC = startSOC;
end

reachesTarget = isfinite(seconds) && distanceNM <= availableDistanceNM && ...
    fuelLb <= usableFuelLb && endSOC >= prop.battery_min_soc && ...
    batteryKW <= prop.battery_discharge_bus_limit_kw()+1e-8;
result = struct('reaches_target',reachesTarget,'acceleration_sec',seconds, ...
    'distance_nm',distanceNM,'battery_draw_kwh',energyKWh,'fuel_lb',fuelLb, ...
    'start_soc',startSOC,'end_soc',endSOC,'target_ktas',condition.ktas);
end
