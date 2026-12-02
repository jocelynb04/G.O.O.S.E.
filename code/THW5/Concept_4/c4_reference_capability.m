function points = c4_reference_capability(J,A,g,a,p,W)
R = J.rfp_performance_requirements;
S = g.S_ref;
alt = R.cruise_capability_density_altitude_ft;
samples = A.design_constraint_speed_samples;
names = ["climb_sea_level";"climb_10000ft";"cruise_180ktas";"motor_out_climb"];
altitude = [0;10000;alt;0];
roc = [R.required_roc_sea_level_fpm;R.required_roc_10000ft_fpm; ...
    0;R.required_oei_roc_sea_level_fpm_if_multiengine];
required = nan(4,1);
for k = [1 2 4]
    point = c4_required_climb_hp(W,S,altitude(k),roc(k),a,p.eta_p_climb,samples);
    if ~isempty(point), required(k) = point.hp; end
end
cruise = constraint_cruise_speed_C4(W,S,alt,R.required_cruise_capability_ktas,a,p.eta_p_cruise);
if ~isempty(cruise), required(3) = cruise.hp; end

motor_bus = nan(size(required));
generator_bus = nan(size(required));
generator_terminal = nan(size(required));
turbine_shaft = nan(size(required));
for k = 1:numel(required)
    [generator_bus(k),generator_terminal(k),turbine_shaft(k)] = ...
        p.generator_available_bus_kw(altitude(k));
    if isfinite(required(k)), motor_bus(k) = p.motor_bus_kw(required(k)); end
end
% Apply the mission climb split, allowing the battery to cover generator shortfall.
share = [J.propulsion.phi.climb;J.propulsion.phi.climb;0;J.propulsion.phi.climb];
battery = max(share.*motor_bus,motor_bus-generator_bus);
motor_available = p.P_SL*p.motor_continuous_fraction*[1;1;1;(p.n_motors-1)/p.n_motors];
pack_limit = repmat(p.battery_discharge_limit_bus_kw(),size(required));
status = repmat("FAIL_INSTANTANEOUS_POWER",4,1);
status(required<=motor_available & battery<=pack_limit) = "POWER_ONLY_DURATION_UNVERIFIED";
if required(3)<=motor_available(3) && motor_bus(3)<=generator_bus(3)
    status(3) = "GENERATOR_ONLY_POWER_SCREEN_PASS";
elseif required(3)<=motor_available(3) && battery(3)<=pack_limit(3)
    status(3) = "BATTERY_ASSIST_DURATION_UNVERIFIED";
end
status(~isfinite(required)) = "NO_AERODYNAMIC_POINT";
status(4) = "UNVERIFIED_FAILED_PROP_DRAG_AND_YAW";
points = table(names,altitude,required,motor_available,motor_bus, ...
    turbine_shaft,generator_terminal,generator_bus,battery,pack_limit,status, ...
    'VariableNames',{'condition','altitude_ft','required_motor_shaft_hp','available_motor_shaft_hp', ...
    'required_motor_bus_kw','available_turbine_shaft_kw','available_generator_terminal_kw', ...
    'available_generator_bus_kw','required_battery_bus_kw','available_battery_bus_kw','status'});
end
