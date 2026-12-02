function study = run_concept4_reference_study(output_dir)
root = fileparts(mfilename('fullpath'));
if nargin < 1, output_dir = fullfile(root,'results','reference_208b'); end
J = jsondecode(fileread(fullfile(root,'Concept4_reference_aircraft.json')));
A = jsondecode(fileread(fullfile(root,'Concept4_integration_assumptions.json')));
bsfc = [0.40;0.55;0.65];
labels = ["historical_assumption";"preliminary_sensitivity";"conservative_sensitivity"];
folders = ["bsfc_040","bsfc_055","bsfc_065"];
primary = run_concept4_lightweight_fixedwing([],output_dir);
write_case_tables(primary,output_dir,J,A);
cases = cell(3,1);
rows = cell(3,1);
for k = 1:3
    folder = fullfile(output_dir,folders(k));
    r = run_concept4_lightweight_fixedwing([],folder,bsfc(k));
    cases{k} = r;
    write_case_tables(r,folder,J,A);
    values = nan(1,10);
    if ~isempty(r.mission)
        m = r.mission.segments;
        values = [r.OEW_breakdown_lb.total,r.mission.total_fuel_lb, ...
            r.installed_battery_capacity_kwh,r.OEW_breakdown_lb.prop_battery,r.mission.soc_end, ...
            max([m.turbine_shaft_kw]),max([m.generator_terminal_kw]), ...
            max([m.generator_bus_kw]),max([m.battery_bus_kw]),max([m.motor_shaft_kw])];
    end
    rows{k} = [{bsfc(k),labels(k),r.converged,r.weight_lb,r.weight_margin_lb, ...
        r.converged && r.weight_margin_lb>=0,r.mass_closure_residual_lb,r.motor_shaft_rating_hp}, ...
        num2cell(values),{string(r.status),string(r.failure_reason)}];
end
comparison = cell2table(vertcat(rows{:}),'VariableNames', ...
    {'bsfc_lb_per_shp_hr','assumption','converged','takeoff_weight_lb','team_target_margin_lb', ...
    'team_weight_target_met','closure_residual_lb','motor_nameplate_shp','OEW_lb','fuel_lb', ...
    'battery_capacity_kwh','battery_weight_lb','final_soc','peak_turbine_shaft_kw', ...
    'peak_generator_terminal_kw','peak_generator_bus_kw','peak_battery_bus_kw', ...
    'peak_motor_shaft_kw','status','failure_reason'});
writetable(comparison,fullfile(output_dir,'fuel_sensitivity.csv'));
plot_sensitivity(comparison,output_dir);
diagram = run_concept4_constraint_diagram_style(primary,output_dir);
codr = c4_codr_performance(J,A,primary,output_dir);
study = struct('primary',primary,'cases',{cases},'sensitivity',comparison,'diagram',diagram,'codr',codr);
end

function write_case_tables(r,folder,J,A)
p = SeaplaneProp_Concept4(J);
g = SeaplaneGeom(J,p);
a = SeaplaneAero_Concept4(J,g);
p.P_SL = r.motor_shaft_rating_hp;
if ~isempty(r.mission)
    p.battery_installed_mass_kg = r.OEW_breakdown_lb.prop_battery/2.20462262185;
    p.battery_capacity_kwh = r.installed_battery_capacity_kwh;
    m = struct2table(r.mission.segments);
    dt = m.duration_min/60;
    energy = [sum(m.turbine_shaft_kw.*dt);sum(m.generator_terminal_kw.*dt); ...
        sum(m.generator_bus_kw.*dt);sum(max(m.battery_bus_kw,0).*dt); ...
        sum(max(-m.battery_bus_kw,0).*dt);sum(m.motor_bus_kw.*dt);sum(m.motor_shaft_kw.*dt); ...
        sum(m.pack_energy_change_kwh);max(abs(m.generator_bus_kw+m.battery_bus_kw-m.motor_bus_kw))];
    quantity = ["turbine_shaft";"generator_terminals";"generator_DC_bus";"battery_DC_discharge"; ...
        "battery_DC_charge";"motor_DC_demand";"motor_shaft";"net_pack_deficit";"max_DC_balance_error"];
    unit = [repmat("kWh",8,1);"kW"];
    writetable(table(quantity,energy,unit),fullfile(folder,'power_energy_balance.csv'));
end

checks = r.verification.checks;
condition = [r.capability.condition;"span";"reserve_buoyancy";"team_weight_target"; ...
    "provisional_landing_stall_screen"; ...
    "range_and_reserve";"water_takeoff";"water_landing";"flooding_and_heel"; ...
    "turbine_and_generator_out_endurance";"operational_recharge"; ...
    "dock_crosswind_seastate_turnaround_ifr_fiki_cabin_noise"];
weight_status = "NOT_ASSESSED";
if r.converged && r.weight_margin_lb>=0, weight_status = "TEAM_TARGET_MET"; end
if r.converged && r.weight_margin_lb<0, weight_status = "FAIL_TEAM_WEIGHT_TARGET"; end
atm = isa_atmosphere_C4(0);
stall_limit = 0.5*atm.rho_slug_ft3*(A.landing_stall_screen_kias*1.687809857)^2 ...
    *a.CLmax_landing/A.landing_stall_screen_weight_ratio;
stall_status = "FAIL_PROVISIONAL_SCREEN";
if r.weight_lb/g.S_ref<=stall_limit, stall_status = "PASS_PROVISIONAL_SCREEN"; end
status = [r.capability.status;string(checks.wingspan.status);string(checks.buoyancy.status); ...
    weight_status;stall_status;string(checks.range_and_reserve.status);string(checks.water_takeoff_2000ft); ...
    string(checks.water_landing_2000ft);repmat("NOT_VERIFIED",4,1)];
writetable(table(condition,status),fullfile(folder,'requirement_verification.csv'));

altitude_ft = repelem([0;10000],3);
scenario = repmat(["nominal";"one_generator_machine_out";"common_turbine_out"],2,1);
failed_machines = repmat([0;1;0],2,1);
failed_turbines = repmat([0;0;1],2,1);
bus = zeros(6,1);
terminal = zeros(6,1);
shaft = zeros(6,1);
motor_bus = nan(6,1);
for k = 1:6
    [bus(k),terminal(k),shaft(k)] = p.generator_available_bus_kw( ...
        altitude_ft(k),failed_machines(k),failed_turbines(k));
    if altitude_ft(k)==0
        motor_bus(k) = r.capability.required_motor_bus_kw(1);
    else
        motor_bus(k) = r.capability.required_motor_bus_kw(3);
    end
end
battery_bus_kw = max(0,motor_bus-bus);
installed_pack_kw = nan(6,1);
if ~isempty(r.mission), installed_pack_kw(:) = p.battery_discharge_limit_bus_kw(); end
instantaneous_battery_limit_met = battery_bus_kw<=installed_pack_kw;
writetable(table(altitude_ft,scenario,shaft,terminal,bus,motor_bus,battery_bus_kw, ...
    installed_pack_kw,instantaneous_battery_limit_met),fullfile(folder,'generation_contingencies.csv'));

% Published alternate envelope only. No compatible 13000 installation is modeled.
f = g.float_data;
alternative = J.concept4_geometry.float_comparator;
model = ["8750";"13000";"8750";"13000"];
evaluated_weight_lb = repelem([r.weight_lb;J.sizing.optional_team_MTOW_target_lbf],2);
full_displacement_lb = repmat([f.count*f.reference_full_displacement_lb_each; ...
    2*alternative.full_displacement_lb_each],2,1);
required_lb = (1+J.rfp_performance_requirements.freshwater_excess_buoyancy_fraction)*evaluated_weight_lb;
margin_lb = full_displacement_lb-required_lb;
system_weight_lb = repmat([J.weights.float_system_installed_weight_lb;alternative.system_weight_lb],2,1);
length_ft = repmat([f.length_ft;alternative.length_ft],2,1);
beam_ft = repmat([f.beam_ft;alternative.beam_ft],2,1);
height_ft = repmat([f.height_ft;alternative.height_ft],2,1);
inner_gap_at_reference_spacing_ft = f.centerline_spacing_ft-beam_ft;
fit_status = repmat(["REFERENCE_CONCEPT_ENVELOPE";"INSTALLATION_UNVERIFIED"],2,1);
installation_mass_delta_lb = system_weight_lb-J.weights.float_system_installed_weight_lb;
margin_after_system_mass_delta_lb = margin_lb- ...
    (1+J.rfp_performance_requirements.freshwater_excess_buoyancy_fraction)*installation_mass_delta_lb;
condition = struct('alt_ft',10000,'ktas',180);
base_drag = a.drag_breakdown(condition);
J.concept4_geometry.floats.length_ft = alternative.length_ft;
J.concept4_geometry.floats.beam_ft = alternative.beam_ft;
J.concept4_geometry.floats.height_ft = alternative.height_ft;
J.concept4_geometry.openvsp_air_wetted_area_ft2 = struct();
alternate_aero = SeaplaneAero_Concept4(J,SeaplaneGeom(J,p));
alt_drag = alternate_aero.drag_breakdown(condition);
pontoon_cd0_180ktas_10000ft_geometry_only = repmat( ...
    [base_drag.components.pontoons.CD0;alt_drag.components.pontoons.CD0],2,1);
writetable(table(model,evaluated_weight_lb,full_displacement_lb,required_lb,margin_lb, ...
    system_weight_lb,installation_mass_delta_lb,margin_after_system_mass_delta_lb, ...
    length_ft,beam_ft,height_ft,inner_gap_at_reference_spacing_ft,fit_status, ...
    pontoon_cd0_180ktas_10000ft_geometry_only),fullfile(folder,'float_buoyancy_comparison.csv'));
write_json_C4(fullfile(folder,'aero_drag_breakdown.json'),base_drag);
end

function plot_sensitivity(T,folder)
fig = figure('Visible','off','Color','w');
cleanup = onCleanup(@() close(fig));
layout = tiledlayout(fig,2,1);
ax = nexttile(layout);
plot(ax,T.bsfc_lb_per_shp_hr,T.takeoff_weight_lb,'o-','DisplayName','Evaluated takeoff weight');
yline(ax,T.takeoff_weight_lb(1)+T.team_target_margin_lb(1),'--','DisplayName','Team target');
ylabel(ax,'Weight (lb)');
legend(ax,'Location','best');
grid(ax,'on');
ax = nexttile(layout);
plot(ax,T.bsfc_lb_per_shp_hr,T.fuel_lb,'o-');
ylabel(ax,'Mission fuel (lb)');
xlabel(ax,'Assumed BSFC (lb/(shp h))');
grid(ax,'on');
title(layout,'Constant BSFC sensitivity, 8750 reference float installation');
exportgraphics(fig,fullfile(folder,'fuel_sensitivity.png'),'Resolution',200);
savefig(fig,fullfile(folder,'fuel_sensitivity.fig'));
end
