function out = run_concept4_lightweight_fixedwing(Sref_ft2, output_dir, bsfc)
root = fileparts(mfilename('fullpath'));
J = jsondecode(fileread(fullfile(root,'Concept4_reference_aircraft.json')));
A = jsondecode(fileread(fullfile(root,'Concept4_integration_assumptions.json')));
if nargin >= 3 && ~isempty(bsfc)
    validateattributes(bsfc,{'numeric'},{'scalar','real','finite','positive'});
    J.propulsion.BSFC_lb_per_hp_hr = bsfc;
end
p = SeaplaneProp_Concept4(J);
g = SeaplaneGeom(J,p);
if nargin >= 1 && ~isempty(Sref_ft2)
    g.S_ref = Sref_ft2;
end
if nargin < 2
    output_dir = fullfile(root,'results','reference_208b');
end
a = SeaplaneAero_Concept4(J,g);
h = SeaplaneHydro_Concept4(J,g,a);
w = SeaplaneWeights(J,g,p);
m = Concept4Mission(J,g,a,p,A);
W = J.sizing.W_TO_guess_lbf;
target = J.sizing.optional_team_MTOW_target_lbf;
history = nan(J.sizing.max_iter,6);
converged = false;
failure_reason = '';
flight = [];
bd = [];
residual = NaN;
iterations = 0;

for k = 1:J.sizing.max_iter
    p.battery_installed_mass_kg = [];
    points = c4_reference_capability(J,A,g,a,p,W);
    demand = points.required_motor_shaft_hp(1:3);
    if any(~isfinite(demand))
        flight = [];
        bd = [];
        residual = NaN;
        failure_reason = 'No clean aerodynamic solution for at least one AEO capability condition.';
        break
    end
    p.P_SL = max(max(demand)/p.motor_continuous_fraction*(1+A.motor_power_margin_fraction), ...
        A.ground_phases.takeoff.shaft_hp);
    try
        probe = m.run(W,'std_mission',true);
        usable_soc = p.battery_initial_soc-p.battery_min_soc;
        p.battery_capacity_kwh = max(A.minimum_battery_capacity_kwh, ...
            probe.peak_cumulative_pack_deficit_kwh/usable_soc*(1+A.battery_energy_margin_fraction));
        energy_mass = p.battery_capacity_kwh/J.propulsion.battery_specific_energy_kwh_per_kg;
        peak = max(probe.peak_battery_discharge_bus_kw,max(points.required_battery_bus_kw(1:3)));
        power_mass = peak*(1+A.battery_power_margin_fraction) ...
            /(p.eta_battery_discharge*J.propulsion.battery_specific_power_kw_per_kg);
        p.battery_installed_mass_kg = max(energy_mass,power_mass);
        flight = m.run(W,'std_mission',false);
    catch ME
        if ~strcmp(ME.identifier,'C4:MissionInfeasible') && ~strcmp(ME.identifier,'C4:Stall')
            rethrow(ME);
        end
        flight = [];
        bd = [];
        residual = NaN;
        failure_reason = ME.message;
        break
    end
    bd = w.OEW_breakdown(W);
    gross = bd.total+w.payload()+flight.total_fuel_lb;
    residual = W-gross;
    history(k,:) = [k,W,gross,p.P_SL,p.battery_capacity_kwh,bd.prop_battery];
    iterations = k;
    if abs(residual) <= J.sizing.tol_rel*W
        converged = true;
        break
    end
    if k==J.sizing.max_iter || gross>A.max_gross_weight_search_lb
        failure_reason = 'Weight iteration exceeded its configured iteration or search bound.';
        break
    end
    W = W-J.sizing.relaxation*residual;
end

points = c4_reference_capability(J,A,g,a,p,W);
if isempty(flight)
    points.available_battery_bus_kw(:) = NaN;
    needs_pack = points.required_battery_bus_kw>0 & ...
        points.status~="UNVERIFIED_FAILED_PROP_DRAG_AND_YAW";
    points.status(needs_pack) = "NO_INSTALLED_PACK_CLOSED";
end
verification = Concept4Verification(J,struct('weight_lb',W,'geom',g, ...
    'hydro',h,'capability',points,'mission',flight));
status = 'REFERENCE_CASE_INFEASIBLE';
if isempty(failure_reason) && converged
    if startsWith(verification.checks.buoyancy.status,'FAIL')
        status = 'WEIGHT_CLOSED_REFERENCE_FLOATS_INFEASIBLE';
    else
        status = 'WEIGHT_CLOSED_PRELIMINARY_SCREENS_ONLY';
    end
end
H = array2table(history(1:iterations,:),'VariableNames', ...
    {'Iteration','InputWeight_lb','CalculatedWeight_lb','MotorRating_hp', ...
    'BatteryCapacity_kWh','BatteryMass_lb'});
out = struct('status',status,'failure_reason',failure_reason,'converged',converged, ...
    'wing_area_ft2',g.S_ref,'wing_span_ft',g.b,'aspect_ratio',g.AR, ...
    'tail_geometry',g.tail_layout, ...
    'weight_lb',W,'team_weight_limit_lb',target,'weight_margin_lb',target-W, ...
    'mass_closure_residual_lb',residual,'payload_lb',w.payload(), ...
    'motor_shaft_rating_hp',p.P_SL,'turbine_count',p.n_engines,'generator_machine_count',p.n_generators, ...
    'turbine_continuous_shaft_kw',J.propulsion.engine_max_continuous_shaft_kw, ...
    'turbine_takeoff_shaft_kw',J.propulsion.engine_takeoff_shaft_kw, ...
    'turbine_takeoff_duration_min',J.propulsion.engine_takeoff_duration_min, ...
    'generator_terminal_limit_kw',J.propulsion.generator_electrical_limit_kw, ...
    'fuel_model_status','PROVISIONAL_CONSTANT_BSFC', ...
    'bsfc_lb_per_shp_hr',p.BSFC, ...
    'installed_battery_capacity_kwh',[],'installed_battery_bus_limit_kw',[], ...
    'OEW_breakdown_lb',bd,'verification',verification,'mission',flight, ...
    'capability',points,'history',H);
if ~isempty(flight)
    out.installed_battery_capacity_kwh = p.battery_capacity_kwh;
    out.installed_battery_bus_limit_kw = p.battery_discharge_limit_bus_kw();
end
if ~isempty(output_dir)
    if ~isfolder(output_dir), mkdir(output_dir); end
    summary = rmfield(out,{'history','capability','mission'});
    write_json_C4(fullfile(output_dir,'summary.json'),summary);
    writetable(H,fullfile(output_dir,'iteration_history.csv'));
    writetable(points,fullfile(output_dir,'capability.csv'));
    rows = table();
    if ~isempty(flight), rows = struct2table(flight.segments); end
    if isempty(flight)
        % Replace any previous mission table with an explicit failure record.
        rows = table(string(failure_reason),'VariableNames',{'failure_reason'});
    end
    writetable(rows,fullfile(output_dir,'mission_segments.csv'));
    if ~isempty(bd)
        writetable(table(string(fieldnames(bd)),cell2mat(struct2cell(bd)), ...
            'VariableNames',{'component','weight_lb'}),fullfile(output_dir,'component_weights.csv'));
    else
        writetable(table(string(failure_reason),'VariableNames',{'failure_reason'}), ...
            fullfile(output_dir,'component_weights.csv'));
    end
end
end
