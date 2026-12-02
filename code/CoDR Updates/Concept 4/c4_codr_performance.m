function out = c4_codr_performance(J,A,r,folder)
if ~r.converged || isempty(r.mission)
    error('C4:CODR','CODR analysis requires a completed primary sizing case.');
end
P = J.propulsion;
R = J.rfp_performance_requirements;
p = SeaplaneProp_Concept4(J);
p.P_SL = r.motor_shaft_rating_hp;
p.battery_capacity_kwh = r.installed_battery_capacity_kwh;
p.battery_installed_mass_kg = r.OEW_breakdown_lb.prop_battery/2.20462262185;
g = SeaplaneGeom(J,p);
a = SeaplaneAero_Concept4(J,g);
m = Concept4Mission(J,g,a,p,A);
W = r.weight_lb;
alt = R.cruise_capability_density_altitude_ft;
fuel = W-r.OEW_breakdown_lb.total-r.payload_lb;
segments = c4_segments(J.missions.std_mission.segments);
cruise_idx = find(cellfun(@(s) strcmp(s.type,'cruise'),segments),1);
mission_speed = segments{cruise_idx}.ktas;
design_range = R.required_range_nmi;
requirement_speed = R.required_cruise_capability_ktas;
[bus_kw,terminal_kw,shaft_kw] = p.generator_available_bus_kw(alt);
continuous_motor_shp = min(p.P_SL*p.motor_continuous_fraction, ...
    bus_kw/p.motor_bus_kw(1));
residual = @(speed) continuous_motor_shp - ...
    segment_cruise_C4(W,speed,alt,a,p.eta_p_cruise).shaft_hp;
% Find the high-speed power intersection on the clean polar. The bracket
% is a model search limit. No VMO or certified speed envelope is available.
max_speed = fzero(residual,[mission_speed,300]);
at180 = segment_cruise_C4(W,requirement_speed,alt,a,p.eta_p_cruise);
at180_shaft = at180.shaft_hp;
at180_bus = p.motor_bus_kw(at180_shaft);
at180_terminal = at180_bus/p.eta_rectifier;
at180_turbine = at180_terminal/p.eta_generator;
can_sustain_180 = at180_shaft<=continuous_motor_shp;

trial180 = fly(requirement_speed,design_range);
trial_rows = trial180.segments;
cruise_rows = trial_rows(strcmp({trial_rows.phase},'cruise'));
full180 = summarize("design_180",requirement_speed,design_range,trial180,fuel);
full180.cruise_peak_battery_bus_kw = max([cruise_rows.battery_bus_kw]);
full180.fuel_shortfall_lb = max(0,-full180.fuel_remaining_lb);

at130 = range_limit(mission_speed);
% Rank the estimated cruise fuel per mile using the clean polar at the
% midpoint weight. Replay nearby speeds through the full mission model.
speeds = mission_speed:2:floor(max_speed);
drag = arrayfun(@(speed) a.flight_forces(W-fuel/2,speed,alt,'clean').drag_lb,speeds);
[~,index] = min(drag);
candidates = unique(max(mission_speed,min(max_speed,speeds(index)+[-4,-2,0,2,4])));
best = at130;
for speed = candidates
    trial = range_limit(speed);
    if trial.range_nmi>best.range_nmi, best = trial; end
end
best.case_name = "best_tested_range";
baseline = summarize("design_130",mission_speed,design_range,r.mission,fuel);

F = J.geometry.fuselage;
% Cross sections are symmetric superellipses or ellipses. The gamma
% factor is the exact enclosed sectional area for an equal exponent.
exponent = F.station_section_exponent;
section = F.station_width_ft.*F.station_height_ft ...
    .*gamma(1+1./exponent).^2./gamma(1+2./exponent);
station = g.l_fus*F.station_x_fraction;
area_curve = pchip(station,section);
volume = integral(@(x)ppval(area_curve,x),station(1),station(end), ...
    'Waypoints',station(2:end-1));
wing_loading = W/g.S_ref;
parameters = ["Range";"Max TOGW";"Wingspan";"Wing Area";"Max Cruise";"Fuselage Volume";"Wing Loading"];
values = [design_range;W;g.b;g.S_ref;max_speed;volume;wing_loading];
units = ["nmi";"lb";"ft";"ft²";"KTAS";"ft³";"psf"];
verification = ["Modeled design range; installed usable fuel unverified";"PRELIMINARY estimated TOGW"; ...
    "PRELIMINARY PASS fixed reference geometry";"PRELIMINARY model input"; ...
    "Preliminary calculated maximum steady-level cruise";"PRELIMINARY external station integration"; ...
    "PRELIMINARY derived from estimated TOGW"];
slide = table(parameters,values,units,verification, ...
    'VariableNames',{'Parameter','ReportedValue','Units','VerificationStatus'});
out = struct('slide',slide,'design130',baseline,'design180',full180, ...
    'conditional130',at130,'best_tested_range',best,'available_fuel_by_weight_lb',fuel, ...
    'usable_installed_fuel_capacity_lb',[],'team_target_wing_loading_psf',r.team_weight_limit_lb/g.S_ref, ...
    'maximum_continuous_cruise_ktas',max_speed,'fuselage_external_volume_ft3',volume, ...
    'engine_continuous_shaft_available_at_cruise_kw',shaft_kw, ...
    'generator_terminal_available_at_cruise_kw',terminal_kw,'dc_bus_available_at_cruise_kw',bus_kw, ...
    'effective_continuous_motor_shp',continuous_motor_shp,'cruise180_motor_shp',at180_shaft, ...
    'cruise180_bus_kw',at180_bus,'cruise180_turbine_shaft_kw',at180_turbine, ...
    'cruise180_dc_margin_kw',bus_kw-at180_bus,'cruise180_terminal_margin_kw',terminal_kw-at180_terminal, ...
    'cruise180_shaft_margin_kw',shaft_kw-at180_turbine,'cruise180_generator_only',can_sustain_180, ...
    'minimum_soc',P.battery_min_soc,'primary_mission_min_soc',baseline.minimum_soc);
if ~isempty(folder)
    writetable(slide,fullfile(folder,'slide_values.csv'),'Encoding','UTF-8');
    write_json_C4(fullfile(folder,'codr_performance.json'),rmfield(out,'slide'));
    writetable(struct2table(trial_rows),fullfile(folder,'mission_180_segments.csv'));
    writetable(table(station(:),section(:),'VariableNames',{'station_ft','external_section_ft2'}), ...
        fullfile(folder,'fuselage_sections.csv'));
end

    function result = fly(speed,distance)
        trial_segments = segments;
        trial_segments{cruise_idx}.ktas = speed;
        trial_segments{cruise_idx}.distance_nm = distance;
        trial_J = J;
        trial_J.missions.std_mission.segments = trial_segments;
        m.J = trial_J;
        result = m.run(W,'std_mission',false);
    end

    function result = range_limit(speed)
        lo = 0;
        hi = 2*design_range;
        flight = [];
        for k = 1:15
            distance = (lo+hi)/2;
            try
                trial = fly(speed,distance);
                feasible = trial.total_fuel_lb<=fuel;
            catch ME
                if ~any(strcmp(ME.identifier,{'C4:MissionInfeasible','C4:Stall'}))
                    rethrow(ME)
                end
                feasible = false;
            end
            if feasible
                lo = distance;
                flight = trial;
            else
                hi = distance;
            end
        end
        if isempty(flight)
            error('C4:CODR','No feasible bounded mission for %.1f KTAS.',speed);
        end
        result = summarize("conditional_130",speed,lo,flight,fuel);
    end
end

function report = summarize(name,speed,distance,flight,fuel)
rows = flight.segments;
balk = find(strcmp({rows.phase},'balked_landing'),1);
loiter = strcmp({rows.phase},'loiter');
report = struct('case_name',name,'cruise_ktas',speed,'range_nmi',distance, ...
    'block_hr',sum([rows.duration_min])/60,'fuel_used_lb',flight.total_fuel_lb, ...
    'fuel_remaining_lb',fuel-flight.total_fuel_lb,'minimum_soc',min([rows.soc_end]), ...
    'final_soc',flight.soc_end,'balked_landing_entry_soc',rows(balk).soc_start, ...
    'loiter_minutes',sum([rows(loiter).duration_min]),'loiter_fuel_lb',sum([rows(loiter).fuel_burn_lb]), ...
    'peak_battery_bus_kw',flight.peak_battery_discharge_bus_kw, ...
    'peak_generator_bus_kw',max([rows.generator_bus_kw]), ...
    'peak_generator_terminal_kw',max([rows.generator_terminal_kw]), ...
    'peak_turbine_shaft_kw',max([rows.turbine_shaft_kw]));
end
