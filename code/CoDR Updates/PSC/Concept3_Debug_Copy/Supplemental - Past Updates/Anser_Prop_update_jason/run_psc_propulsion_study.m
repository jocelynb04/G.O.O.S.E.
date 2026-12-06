function study = run_psc_propulsion_study()
%RUN_PSC_PROPULSION_STUDY Close the fixed-hardware mass and screen performance.
here = fileparts(mfilename('fullpath'));
J = jsondecode(fileread(fullfile(here,'anser.json')));
o = ttpa_disciplines(fullfile(here,'anser.json'));
payload = o.wts.payload();
usable = 1-J.range_analysis.unusable_fuel_fraction;
dry = o.wts.OEW(J.sizing.W_TO_guess_lbf)+payload;
weightLimit = J.range_analysis.maximum_certificated_weight_exclusive_lb;
[W,residual,flag] = fzero(@(w) mass_residual(w,o,payload,usable),[dry,weightLimit]);
assert(flag>0 && abs(residual)<0.01,'PSC:WeightClosure','Weight closure did not converge.');

mission = concept3_mission_energy(W,o,CheckLimits=false);
fuel = mission.fuel_lb*(1+o.miss.reserve_fuel_fraction)/usable;
tank = o.geom.wing_fuel_volume()*o.wts.rho_fuel;
WS = W/o.geom.S_ref;
WP = W/o.prop.P_SL;
[powerLimit,landingLimit,names] = run_constraints(WS,o);
passes = isfinite(powerLimit(:)) & WP <= powerLimit(:) | ...
    isfinite(landingLimit(:)) & WS <= landingLimit(:);
checks = table(names(:),powerLimit(:),landingLimit(:),passes, ...
    'VariableNames',{'Condition','Max_WP_lb_per_hp','Max_WS_lb_per_ft2','Pass'});
cruiseIndex = find(string({o.cons.type})=="cruise_speed");
configuredCruise = get_con(cruiseIndex,o.cons);
[~,configuredDetails] = constraint_cruise_speed(WS,o,cruiseIndex);
o.cons(cruiseIndex).ktas = 150;
[wp150,c150] = constraint_cruise_speed(WS,o,cruiseIndex);
available = o.prop.P_SL*[c150.kP;configuredDetails.kP];
required = available.*WP./[wp150;powerLimit(cruiseIndex)];
cruise = table([150; configuredCruise.ktas],required,available,required<=available, ...
    'VariableNames',{'Speed_ktas','Required_shaft_hp','Available_shaft_hp','Pass'});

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
    'matching_diagram',checks,'cruise_power_screen',cruise);
disp(rmfield(study,{'matching_diagram','cruise_power_screen'}));
disp(checks);
disp(cruise);
end

function residual = mass_residual(W,o,payload,usable)
    mission = concept3_mission_energy(W,o,CheckLimits=false);
    fuel = mission.fuel_lb*(1+o.miss.reserve_fuel_fraction)/usable;
    residual = W-o.wts.OEW(W)-payload-fuel;
end
