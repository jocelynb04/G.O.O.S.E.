function out = run_concept4_water_screen(output_dir)
%RUN_CONCEPT4_WATER_SCREEN Read-only assessment of the saved 0.45 case.
% An optional new output directory receives the preliminary CSVs and plot.
arguments
    output_dir (1,1) string = ""
end
root = fileparts(mfilename('fullpath'));
saved = fullfile(root,'results','reference_208b');
J = jsondecode(fileread(fullfile(root,'Concept4_reference_aircraft.json')));
R = jsondecode(fileread(fullfile(saved,'summary.json')));
assert(R.converged && R.bsfc_lb_per_shp_hr==0.45 && R.wing_area_ft2==279);
req = J.rfp_performance_requirements;
altitude = req.water_field_density_altitude_ft;
atm = isa_atmosphere_C4(altitude);
p = SeaplaneProp_Concept4(J);
p.P_SL = R.motor_shaft_rating_hp;
p.battery_capacity_kwh = R.installed_battery_capacity_kwh;
p.battery_installed_mass_kg = R.OEW_breakdown_lb.prop_battery/2.20462262185;
g = SeaplaneGeom(J,p);
a = SeaplaneAero_Concept4(J,g);
h = SeaplaneHydro_Concept4(J,g,a);
W = R.weight_lb;
S = g.S_ref;
knots = 1.687809857;
obstacle = req.water_obstacle_height_ft;
takeoff_limit = req.max_water_takeoff_over_50ft_ft;
landing_limit = req.max_water_landing_over_50ft_ft;
vs = @(weight,cl) sqrt(2*weight./(atm.rho_slug_ft3*S*cl))/knots;

mission = readtable(fullfile(saved,'mission_segments.csv'),'TextType','string');
row = mission(find(mission.phase=="takeoff",1),:);
max_bus = p.battery_discharge_limit_bus_kw();
motor_continuous = p.P_SL*p.motor_continuous_fraction;
max_hp = min(motor_continuous,max_bus/p.motor_bus_kw(1));
usable_bus_kwh = (row.soc_start-J.propulsion.battery_min_soc) ...
    *p.battery_capacity_kwh*p.eta_battery_discharge;
power = table(motor_continuous,p.P_SL,max_bus,max_hp,row.soc_start, ...
    usable_bus_kwh,60*usable_bus_kwh/p.motor_bus_kw(max_hp), ...
    row.shaft_power_hp,row.duration_min,row.battery_bus_kw,row.soc_end, ...
    'VariableNames',{'continuous_motor_shp','peak_motor_shp','battery_bus_limit_kw', ...
    'electric_only_limit_shp','takeoff_entry_soc','usable_bus_kwh','minutes_at_limit_energy_only', ...
    'mission_takeoff_shp','mission_takeoff_min','mission_takeoff_bus_kw','mission_takeoff_exit_soc'});

% Liftoff/touchdown factors are sensitivity inputs, with no rotation/flare data.
liftoff_factor = [1;1.1;1.2];
liftoff_kt = vs(W,a.CLmax_takeoff)*liftoff_factor;
% T <= P/V for an ideal propulsive system. Ignoring opposing forces,
% dx/dV >= m*V^2/P. This is a water-run lower bound through the stated speed.
minimum_water_ft = (W/32.174)*(liftoff_kt*knots).^3/(3*550*max_hp);
takeoff = table(liftoff_factor,liftoff_kt,minimum_water_ft, ...
    takeoff_limit-minimum_water_ft,'VariableNames',{'liftoff_stall_factor','liftoff_ktas', ...
    'ideal_water_run_lower_bound_ft','maximum_remaining_distance_ft'});
% Constant-angle approach with no explicit flare. Reserve the balance
% for flare plus water run. Work-energy gives mean retarding force to stop.
[angle,factor] = ndgrid([2.5,3,3.5,4],[1,1.05,1.10]);
approach_ft = obstacle./tand(angle(:));
remaining_ft = landing_limit-approach_ft;
touchdown_kt = factor(:)*vs(W,a.CLmax_landing);
mean_decel_g = (touchdown_kt*knots).^2./(2*32.174*remaining_ft);
landing = table(angle(:),1.3*vs(W,a.CLmax_landing)*ones(numel(angle),1),factor(:), ...
    touchdown_kt,approach_ft,remaining_ft,mean_decel_g, ...
    'VariableNames',{'path_deg','approach_ktas','touchdown_stall_factor', ...
    'touchdown_ktas','straight_path_ft','remaining_budget_ft','mean_decel_g_to_stop_if_no_flare'});

% Sample the existing planing correlation and preserve all rejected points.
% The validity tests bound the correlation; the speed of actual hump/step
% transition is unknown, including within the accepted numerical domain.
[speed,trim,cl] = ndgrid((1:0.5:105)',[3 4 5],[0.4 0.6 0.8]);
speed = speed(:); trim = trim(:); cl = cl(:);
water_drag = nan(size(speed));
water_load = nan(size(speed));
status = strings(size(speed));
for i = 1:numel(speed)
    f = a.flight_forces(W,speed(i),altitude,'takeoff_flaps_gear_up',cl(i));
    water_load(i) = max(0,W-f.lift_lb);
    try
        d = h.planing_resistance(speed(i),W,f.lift_lb,trim(i));
        status(i) = d.regime;
        if status(i)=="prismatic_planing_screen"
            water_drag(i) = d.hydrodynamic_drag_lb;
        end
    catch err
        if ~strcmp(err.identifier,'C4:PlaningValidity'), rethrow(err); end
        status(i) = string(err.message);
    end
end
planing = table(speed,trim,cl,water_load,water_drag,status,'VariableNames', ...
    {'speed_kt','trim_deg','wing_cl','water_load_lb','planing_drag_lb','status'});

floats = readtable(fullfile(saved,'float_buoyancy_comparison.csv'));
floats = floats(abs(floats.evaluated_weight_lb-W)<1e-6,:);
sweep = readtable(fullfile(saved,'constraint_weight_sweep.csv'),'TextType','string');
loading = sort(unique(sweep.wing_loading_psf));
weights = loading*S;
ideal_run = (weights/32.174).*(1.1*knots*vs(weights,a.CLmax_takeoff)).^3/(3*550*max_hp);
sweep_screen = table(loading,weights,ideal_run,nan(size(weights)),nan(size(weights)), ...
    'VariableNames',{'wing_loading_psf','weight_lb','ideal_water_run_lower_bound_ft', ...
    'takeoff_constraint_lb_per_shp','landing_distance_ft'});

item = ["8750 reserve buoyancy";"13000 full displacement after weight penalty"; ...
    "13000 installed reserve buoyancy";"Mission takeoff power and SOC budget"; ...
    "8750 water takeoff over 50 ft";"8750 water landing from 50 ft"; ...
    "13000 water takeoff and landing";"Water distance matching curves"];
status = ["FAIL";"PASS";"UNVERIFIED";"PASS";repmat("UNVERIFIED",4,1)];
summary = table(item,status);
out = struct('power',power,'takeoff',takeoff,'landing',landing,'planing',planing, ...
    'floats',floats,'sweep',sweep_screen,'summary',summary);
if strlength(output_dir)>0
    % Require a new directory to protect the approved outputs and prior runs.
    assert(~isfolder(output_dir) && ~isfile(output_dir),'Choose a new output directory.');
    [ok,msg] = mkdir(output_dir);
    assert(ok,msg);
    names = fieldnames(out);
    for i = 1:numel(names)
        writetable(out.(names{i}),fullfile(output_dir,names{i}+".csv"));
    end
    plot_screen(out,output_dir,takeoff_limit,landing_limit);
end
end

function plot_screen(out,folder,takeoff_limit,landing_limit)
fig = figure('Visible','off','Color','w','Position',[80 80 1150 770]);
cleanup = onCleanup(@() close(fig));
tiledlayout(fig,2,2,'TileSpacing','compact');
nexttile
plot(out.takeoff.liftoff_ktas,out.takeoff.ideal_water_run_lower_bound_ft,'o-');
yline(takeoff_limit,'--','Total RFP allowance');
title('Takeoff water-run lower bound');
xlabel('Assumed liftoff speed (KTAS)'); ylabel('Distance (ft)'); grid on
nexttile
rows = out.landing.touchdown_stall_factor==1.05;
plot(out.landing.path_deg(rows),out.landing.straight_path_ft(rows),'o-', ...
    out.landing.path_deg(rows),out.landing.remaining_budget_ft(rows),'s-');
yline(landing_limit,'--','Total RFP allowance');
legend('Straight approach','Flare + water budget','Location','best');
title('Landing distance allocation');
xlabel('Approach path angle (deg)'); ylabel('Distance (ft)'); grid on
nexttile
hold on
for trim = [3 4 5]
    rows = out.planing.trim_deg==trim & out.planing.wing_cl==0.6;
    plot(out.planing.speed_kt(rows),out.planing.planing_drag_lb(rows), ...
        'DisplayName',sprintf('Trim %g deg',trim));
end
legend('Location','best');
title('8750 prismatic planing sensitivity, C_L = 0.6');
xlabel('Water speed (kt)'); ylabel('Water resistance (lbf)'); grid on
nexttile
plot(out.sweep.wing_loading_psf,out.sweep.ideal_water_run_lower_bound_ft);
yline(takeoff_limit,'--','Total RFP allowance');
title('Fixed-wing weight sweep, ideal bound at 1.1 V_S');
xlabel('Wing loading (lb/ft^2)'); ylabel('Water distance (ft)'); grid on
sgtitle('Concept 4 water performance screens');
exportgraphics(fig,fullfile(folder,'water_distance_screens.png'),'Resolution',180);
end
