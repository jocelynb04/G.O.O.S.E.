function out = run_concept4_propeller_water_sensitivity(output_dir)
%RUN_CONCEPT4_PROPELLER_WATER_SENSITIVITY Separate six-foot propeller study.
arguments
    output_dir (1,1) string = ""
end
root = fileparts(mfilename('fullpath'));
J = jsondecode(fileread(fullfile(root,'Concept4_reference_aircraft.json')));
saved = fullfile(root,'results','reference_208b');
R = jsondecode(fileread(fullfile(saved,'summary.json')));
assert(R.converged && R.bsfc_lb_per_shp_hr==0.45 && R.wing_area_ft2==279);
base = run_concept4_water_screen();
p = SeaplaneProp_Concept4(J);
p.P_SL = R.motor_shaft_rating_hp;
p.battery_installed_mass_kg = R.OEW_breakdown_lb.prop_battery/2.20462262185;
p.battery_capacity_kwh = R.installed_battery_capacity_kwh;
g = SeaplaneGeom(J,p);
a = SeaplaneAero_Concept4(J,g);
hydro = SeaplaneHydro_Concept4(J,g,a);
atm = isa_atmosphere_C4(0);
knots = 1.687809857;
W = R.weight_lb;
N = p.n_motors;
assert(N==6);
D = 6;
rpm = 1900;
n = rpm/60;
disk_area = N*pi*(D/2)^2;
shaft_hp = min(150*N,base.power.electric_only_limit_shp);
shaft_per_prop = shaft_hp/N;
bus_kw = p.motor_bus_kw(shaft_hp);
cp = (550*shaft_per_prop)/(atm.rho_slug_ft3*n^3*D^5);
torque_lbft = 550*shaft_per_prop/(2*pi*n);
tip_fps = pi*D*n;
sound_fps = atm.speed_of_sound_m_s/0.3048;
speed_kt = unique([(0:0.5:110)';base.takeoff.liftoff_ktas]);
v = speed_kt*knots;
advance = v/(n*D);
tip_mach = hypot(tip_fps,v)/sound_fps;

% Coplanar projected envelope, with a one-foot illustrative margin at each end.
% Use maximum exterior fuselage width as a conservative projected envelope.
half_body = max(J.geometry.fuselage.station_width_ft)/2;
hub_y = linspace(half_body+D/2+1,g.b/2-D/2-1,N/2);
float_y = J.concept4_geometry.floats.centerline_spacing_ft/2;
float_out = float_y+0.5*[J.concept4_geometry.floats.beam_ft, ...
    J.concept4_geometry.float_comparator.beam_ft];
projected_float_overlap = max(0,float_out-(hub_y(1)-D/2));
geometry = table(g.b,D,rpm,hub_y(1),hub_y(2),hub_y(3),min(diff(hub_y))-D, ...
    1,1,projected_float_overlap(1),projected_float_overlap(2),tip_fps, ...
    tip_fps/sound_fps,cp,torque_lbft,disk_area,'VariableNames', ...
    {'span_ft','diameter_ft','rpm','inner_hub_ft','middle_hub_ft','outer_hub_ft', ...
    'disk_gap_ft','projected_fuselage_gap_ft','projected_wingtip_gap_ft', ...
    'projected_8750_overlap_ft','projected_13000_overlap_ft','rotational_tip_fps', ...
    'static_tip_mach','required_shaft_CP','torque_lbft_per_prop','total_disk_area_ft2'});

ideal = c4_water_disk_thrust(v,shaft_hp,atm.rho_slug_ft3,disk_area,1);
% Uncalibrated disk-power fractions illustrate loss sensitivity. They are
% not propulsive efficiencies, which approach zero at static conditions.
disk65 = c4_water_disk_thrust(v,shaft_hp,atm.rho_slug_ft3,disk_area,0.65);
disk85 = c4_water_disk_thrust(v,shaft_hp,atm.rho_slug_ft3,disk_area,0.85);
forward = nan(numel(v),3);
mask = speed_kt>=60;
forward(mask,:) = (550*shaft_hp)./v(mask).*[0.60 0.70 0.80];
% An assumed forward efficiency is admissible only below the disk ideal.
forward(forward>ideal) = nan;
CL = 0.60;
lift = 0.5*atm.rho_slug_ft3*v.^2*g.S_ref*CL;
air_drag = nan(size(v));
air_drag(1) = 0; % Freestream model with no propwash.
water_drag = nan(size(v));
for i = 2:numel(v)
    try
        f = a.flight_forces(W,speed_kt(i),0,'takeoff_flaps_gear_up',CL);
        air_drag(i) = f.drag_lb;
    catch err
        if ~strcmp(err.identifier,'C4:Reynolds'), rethrow(err); end
    end
    try
        h = hydro.planing_resistance(speed_kt(i),W,lift(i));
        if h.regime=="prismatic_planing_screen"
            water_drag(i) = h.hydrodynamic_drag_lb;
        end
    catch err
        if ~strcmp(err.identifier,'C4:PlaningValidity'), rethrow(err); end
    end
end
surplus = [ideal,disk65,disk85]-air_drag-water_drag;
accel = 32.174/W*surplus;
thrust = table(speed_kt,advance,tip_mach,ideal,disk65,disk85, ...
    forward(:,1),forward(:,2),forward(:,3),lift,air_drag,water_drag, ...
    surplus(:,1),surplus(:,2),surplus(:,3),accel(:,1),accel(:,2),accel(:,3), ...
    'VariableNames',{'speed_kt','advance_ratio','helical_tip_mach','ideal_thrust_lb', ...
    'disk65_thrust_lb','disk85_thrust_lb','forward_eta60_thrust_lb','forward_eta70_thrust_lb', ...
    'forward_eta80_thrust_lb','wing_lift_lb','air_drag_lb','wip8750_planing_drag_lb', ...
    'ideal_surplus_lb','disk65_surplus_lb','disk85_surplus_lb','ideal_accel_fps2', ...
    'disk65_accel_fps2','disk85_accel_fps2'});

% Integrate a drag-free water run at the ideal finite-disk thrust. This is a
% more restrictive lower bound than P/V and still excludes rotation.
takeoff = base.takeoff(:,{'liftoff_stall_factor','liftoff_ktas'});
lower_bound = zeros(height(takeoff),1); bound_time = lower_bound;
cap_bound = lower_bound;
for i = 1:height(takeoff)
    x = linspace(0,takeoff.liftoff_ktas(i)*knots,401)';
    t = c4_water_disk_thrust(x,shaft_hp,atm.rho_slug_ft3,disk_area,1);
    run = c4_water_run(x,t,zeros(size(x)),zeros(size(x)),W,"takeoff");
    lower_bound(i) = run.distance_ft;
    bound_time(i) = run.time_s;
    t_cap = c4_water_disk_thrust(x,base.power.electric_only_limit_shp,atm.rho_slug_ft3,disk_area,1);
    cap_run = c4_water_run(x,t_cap,zeros(size(x)),zeros(size(x)),W,"takeoff");
    cap_bound(i) = cap_run.distance_ft;
end
takeoff.ideal_drag_free_water_bound_ft = lower_bound;
takeoff.ideal_drag_free_water_bound_at_electric_cap_ft = cap_bound;
takeoff.ideal_drag_free_run_time_s = bound_time;
takeoff.ideal_drag_free_bus_energy_kwh = bus_kw*bound_time/3600;
takeoff.available_for_water_drag_and_obstacle_ft = J.rfp_performance_requirements.max_water_takeoff_over_50ft_ft-lower_bound;

% Conditional constant-speed airborne distances at the central speed.
vlo = takeoff.liftoff_ktas(2);
row = find(speed_kt==vlo,1);
polar = a.get_config_polar(struct('alt_ft',0,'ktas',vlo), ...
    struct('config','takeoff_flaps_gear_up'));
qS = 0.5*atm.rho_slug_ft3*(vlo*knots)^2*g.S_ref;
% Zero-duration water run isolates this airborne calculation. The real
% transition must prove compatible rotation, longitudinal trim and speed.
air_start = struct('status',"CONDITIONAL_AIRBORNE_ONLY",'direction',"takeoff", ...
    'speed_fps',vlo*knots,'time_s',0,'distance_ft',0);
case_name = ["disk ideal";"disk power 65%";"disk power 85%";"forward eta 60%";"forward eta 70%";"forward eta 80%"];
at_liftoff = [ideal(row);disk65(row);disk85(row);forward(row,:)'];
airborne_ft = nan(size(at_liftoff));
for i = 1:numel(at_liftoff)
    if ~isfinite(at_liftoff(i)), continue; end
    air = c4_water_takeoff(air_start,at_liftoff(i),qS,polar.CD0,polar.K1,W, ...
        J.rfp_performance_requirements.water_obstacle_height_ft,shaft_hp,p,base.power.takeoff_entry_soc);
    airborne_ft(i) = air.airborne_ft;
end
airborne = table(case_name,at_liftoff,airborne_ft);
propeller_checks = table(["Six-disk spanwise envelope";"Installed disk clearance"; ...
    "150 shp per propeller electrical allocation";"Propeller power absorption at 1900 rpm"; ...
    "Installed low-speed thrust"],["PASS";"UNVERIFIED";"PASS";"UNVERIFIED";"UNVERIFIED"], ...
    'VariableNames',{'item','status'});
out = struct('geometry',geometry,'power',base.power,'thrust',thrust, ...
    'takeoff',takeoff,'airborne',airborne,'landing',base.landing,'floats',base.floats, ...
    'summary',[propeller_checks;base.summary]);
if strlength(output_dir)>0
    assert(~isfolder(output_dir) && ~isfile(output_dir),'Choose a new output directory.');
    [ok,msg] = mkdir(output_dir);
    assert(ok,msg);
    names = fieldnames(out);
    for i = 1:numel(names)
        writetable(out.(names{i}),fullfile(output_dir,names{i}+".csv"));
    end
    plot_results(out,base,output_dir);
end
end

function plot_results(out,base,folder)
fig = figure('Visible','off','Color','w','Position',[60 60 1040 750]);
cleanup = onCleanup(@() close(fig));
tiledlayout(fig,2,1,'TileSpacing','compact');
t = out.thrust;
nexttile
plot(t.speed_kt,[t.ideal_thrust_lb,t.disk65_thrust_lb,t.disk85_thrust_lb], ...
    'LineWidth',1.5);
hold on
plot(t.speed_kt,[t.forward_eta60_thrust_lb,t.forward_eta70_thrust_lb,t.forward_eta80_thrust_lb], ...
    '--','LineWidth',1.1);
legend('Ideal disk','65% shaft-to-disk power','85% shaft-to-disk power', ...
    '60% forward efficiency','70% forward efficiency','80% forward efficiency');
xlabel('Airspeed (KTAS)'); ylabel('Total thrust (lbf)');
title('Six 6-ft propellers at 900 total shp, conditional momentum theory'); grid on
nexttile
hold on
for trim = [3 4 5]
    rows = base.planing.trim_deg==trim & base.planing.wing_cl==0.60;
    plot(base.planing.speed_kt(rows),base.planing.planing_drag_lb(rows),'LineWidth',1.5, ...
        'DisplayName',sprintf('8750 planing, %g° trim',trim));
end
legend('Location','best'); grid on
xlim([0 110]);
xlabel('Water speed (kt)'); ylabel('Water resistance (lbf)');
title('8750 correlation coverage only, displacement and hump unfilled');
exportgraphics(fig,fullfile(folder,'thrust_and_water_resistance.png'),'Resolution',180);
end
