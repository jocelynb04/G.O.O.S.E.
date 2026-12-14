function result = psc_cruise_endurance(model, weightLb, isaAltitudeFt, ktas, initialSOC, usableFuelLb)
%PSC_CRUISE_ENDURANCE Constant-condition energy screen after reaching cruise.
% Evaluate required shaft and bus power, then time to the SOC or fuel limit.
% Acceleration, thermal limits and reserve allocation are separate analyses.
arguments
    model (1,1) struct
    weightLb (1,1) double {mustBePositive,mustBeFinite}
    isaAltitudeFt (1,1) double {mustBeFinite}
    ktas (1,1) double {mustBePositive,mustBeFinite}
    initialSOC (1,1) double {mustBeFinite,mustBeNonnegative}
    usableFuelLb (1,1) double {mustBeFinite,mustBeNonnegative}
end

prop = model.prop;
assert(initialSOC >= prop.battery_min_soc && initialSOC <= prop.battery_max_soc, ...
    'PSC:CruiseSOC','Initial SOC lies outside the battery operating range.');
index = find(string({model.cons.type}) == "cruise_speed");
assert(isscalar(index),'PSC:CruiseCondition','Expected exactly one cruise-speed condition.');
model.cons(index).altitude_ft = isaAltitudeFt;
model.cons(index).ktas = ktas;
model.cons(index).beta = 1;
model.cons(index).method = "drag_based";
model.cons(index).battery_boost = true;
model.cons(index).oei = false;
model.cons(index).power_setting = 1;
[~,details] = constraint_cruise_speed(weightLb/model.geom.S_ref,model,index);
requiredHP = weightLb*details.required_shaft_hp_per_lbf_to;
demandKW = prop.motor_bus_kw(requiredHP) + model.mission_assumptions.accessory_kw;
availableGenKW = prop.generator_available_bus_kw(isaAltitudeFt);
genKW = min(demandKW,availableGenKW);
batteryKW = max(0,demandKW-genKW);
state = get_state(isaAltitudeFt);
liftOK = details.CL <= model.aero.get_CLmax(state,struct('config',"clean"));
powerOK = liftOK && requiredHP <= prop.motor_rating_hp(false) && ...
    batteryKW <= prop.battery_discharge_bus_limit_kw();
usableBatteryKWh = prop.battery_capacity_kwh*model.mission_assumptions.capacity_retention * ...
    (initialSOC-prop.battery_min_soc)*prop.eta_battery_discharge;
fuelRate = prop.generator_fuel_lb_per_hr(genKW,isaAltitudeFt,prop.n_generators);
batteryMinutes = timeToLimit(usableBatteryKWh,batteryKW);
fuelMinutes = timeToLimit(usableFuelLb,fuelRate);
enduranceMinutes = min(batteryMinutes,fuelMinutes);
if ~powerOK
    enduranceMinutes = 0;
end
result = struct('required_shaft_hp',requiredHP,'generator_bus_kw',genKW, ...
    'battery_bus_kw',batteryKW,'fuel_rate_lb_per_hr',fuelRate, ...
    'battery_limit_min',batteryMinutes,'fuel_limit_min',fuelMinutes, ...
    'steady_cruise_limit_min',enduranceMinutes,'power_and_lift_pass',powerOK, ...
    'thermal_limits_verified',false);
end

function minutes = timeToLimit(quantity,ratePerHour)
    if ratePerHour > 0
        minutes = 60*quantity/ratePerHour;
    else
        minutes = Inf;
    end
end
