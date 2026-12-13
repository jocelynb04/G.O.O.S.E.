function study = run_psc_propulsion_study()
%RUN_PSC_PROPULSION_STUDY Close the fixed-hardware mass and screen performance.
configFile = anserSizing.frozenConfig();
J = jsondecode(fileread(configFile));
o = ttpa_disciplines(configFile);
payload = o.wts.payload();
usable = 1-J.range_analysis.unusable_fuel_fraction;
dry = o.wts.OEW(J.sizing.W_TO_guess_lbf)+payload;
weightLimit = J.range_analysis.maximum_certificated_weight_exclusive_lb;
[W,residual,flag] = fzero(@(w) mass_residual(w,o,payload,usable),[dry,weightLimit]);
assert(flag>0 && abs(residual)<0.01,'PSC:WeightClosure','Weight closure did not converge.');

mission = anserSizing.concept3_mission_energy(W,o,CheckLimits=false);
fuel = mission.fuel_lb*(1+o.miss.reserve_fuel_fraction)/usable;
tank = o.geom.wing_fuel_volume()*o.wts.rho_fuel;
WS = W/o.geom.S_ref;
WP = W/o.prop.P_SL;
o.wts.W_TO = W;
waterIndex = find(string({o.cons.type})=="water_takeoff");
[~,water] = anserSizing.constraint_water_takeoff(WS,o,waterIndex);
[powerLimit,landingLimit,names] = anserSizing.run_constraints(WS,o);
passes = isfinite(powerLimit(:)) & WP <= powerLimit(:) | ...
    isfinite(landingLimit(:)) & WS <= landingLimit(:);
checks = table(names(:),powerLimit(:),landingLimit(:),passes, ...
    'VariableNames',{'Condition','Max_WP_lb_per_hp','Max_WS_lb_per_ft2','Pass'});
cruiseIndex = find(string({o.cons.type})=="cruise_speed");
configuredCruise = get_con(cruiseIndex,o.cons);
[~,configuredDetails] = anserSizing.constraint_cruise_speed(WS,o,cruiseIndex);
cruiseSpeed = o.miss.segments(string({o.miss.segments.type})=="cruise").ktas;
cruiseCheck = o;
cruiseCheck.cons(cruiseIndex).ktas = cruiseSpeed;
cruiseCheck.cons(cruiseIndex).power_setting = 0.85;
cruiseCheck.cons(cruiseIndex).battery_boost = false;
[wp150,c150] = anserSizing.constraint_cruise_speed(WS,cruiseCheck,cruiseIndex);
available = o.prop.P_SL*[c150.kP;configuredDetails.kP];
required = available.*WP./[wp150;powerLimit(cruiseIndex)];
cruise = table([cruiseSpeed; configuredCruise.ktas],required,available,required<=available, ...
    'VariableNames',{'Speed_ktas','Required_shaft_hp','Available_shaft_hp','Pass'});
boost = speed_boost_screen(W,o,cruiseIndex,cruiseSpeed,required(2),available(2),mission.minimum_SOC);

phases = string({mission.trace.phase});
climb = max([mission.trace(phases=="climb").shaft_hp]);
balked = max([mission.trace(phases=="balked_landing").shaft_hp]);
study = struct('takeoff_weight_lb',W,'empty_weight_lb',o.wts.OEW(W), ...
    'payload_lb',payload,'loaded_fuel_lb',fuel,'fuel_capacity_screen_lb',tank, ...
    'weight_pass',W<weightLimit,'fuel_capacity_pass',fuel<=tank, ...
    'projected_span_ft',o.geom.b,'wing_loading_psf',WS, ...
    'peak_balked_landing_shaft_hp',balked,'peak_mission_climb_shaft_hp',climb, ...
    'mission_power_energy_pass',mission.feasible,'battery_peak_discharge_kw',mission.peak_discharge_kw, ...
    'minimum_soc',mission.minimum_SOC,'mission_reasons',mission.reasons, ...
    'matching_diagram',checks,'cruise_power_screen',cruise,'speed_boost_screen',boost, ...
    'water_takeoff_screen',water);
study.turbine_reference = o.prop.turbine_reference;
study.turbine_performance = o.prop.turbine_performance;
study.generator_reference = o.prop.generator_reference;
study.BSFC_lb_per_hp_hr = o.prop.BSFC;

fprintf('\nReference turbine: %s\n', o.prop.turbine_reference.model);
fprintf('Turbine power model: %s\n', o.prop.turbine_performance.power_model);
fprintf('Fuel model: %s; assumed BSFC %.3f lb/(shp hr)\n', o.prop.turbine_performance.fuel_model, o.prop.BSFC);
disp(rmfield(study,{'matching_diagram','cruise_power_screen','speed_boost_screen','water_takeoff_screen'}));
disp(checks);
disp(cruise);
disp(boost);
disp(water);
end

function boost = speed_boost_screen(W,o,idx,startSpeed,requiredHP,availableHP,startSOC)
    % Estimate a level dash at constant weight, altitude and propeller efficiency.
    con = get_con(idx,o.cons);
    prop = o.prop;
    generatorKW = prop.generator_available_bus_kw(con.alt,double(con.oei));
    accessoryKW = o.mission_assumptions.accessory_kw;
    targetBatteryKW = max(0,prop.motor_bus_kw(requiredHP)+accessoryKW-generatorKW);
    accelerationBatteryKW = max(0,prop.motor_bus_kw(availableHP)+accessoryKW-generatorKW);
    speeds = linspace(startSpeed,con.ktas,61);
    velocity = speeds * (6076.115 / 3600);
    excessPower = zeros(size(speeds));
    for k = 1:numel(speeds)
        o.cons(idx).ktas = speeds(k);
        [limit,details] = anserSizing.constraint_cruise_speed(W/o.geom.S_ref,o,idx);
        levelHP = details.kP * W / limit;
        excessPower(k) = (availableHP-levelHP) * 550 * details.eta_p;
    end
    seconds = Inf;
    if all(excessPower > 0)
        seconds = trapz(velocity,(W/32.174)*velocity./excessPower);
    end
    batteryDrawKWh = accelerationBatteryKW*(seconds/3600)/prop.eta_battery_discharge;
    usableBatteryKWh = prop.battery_capacity_kwh * o.mission_assumptions.capacity_retention;
    remainingSOC = startSOC - batteryDrawKWh/usableBatteryKWh;
    boost = struct('target_battery_bus_kw',targetBatteryKW, ...
        'acceleration_battery_bus_kw',accelerationBatteryKW, ...
        'estimated_acceleration_sec',seconds,'estimated_battery_draw_kwh',batteryDrawKWh, ...
        'start_soc',startSOC,'estimated_end_soc',remainingSOC, ...
        'battery_energy_pass',isfinite(seconds) && remainingSOC>=prop.battery_min_soc);
end

function residual = mass_residual(W,o,payload,usable)
    mission = anserSizing.concept3_mission_energy(W,o,CheckLimits=false);
    fuel = mission.fuel_lb*(1+o.miss.reserve_fuel_fraction)/usable;
    residual = W-o.wts.OEW(W)-payload-fuel;
end
