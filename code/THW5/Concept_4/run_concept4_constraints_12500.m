function out = run_concept4_constraints_12500(reference, output_dir)
root = fileparts(mfilename('fullpath'));
J = jsondecode(fileread(fullfile(root,'Concept4_reference_aircraft.json')));
A = jsondecode(fileread(fullfile(root,'Concept4_integration_assumptions.json')));
if nargin < 1 || isempty(reference)
    reference = run_concept4_lightweight_fixedwing([],[]);
end
if nargin < 2
    output_dir = fullfile(root,'results','reference_208b');
end
p = SeaplaneProp_Concept4(J);
g = SeaplaneGeom(J,p);
a = SeaplaneAero_Concept4(J,g);
h = SeaplaneHydro_Concept4(J,g,a);
if reference.wing_area_ft2 ~= g.S_ref || reference.wing_span_ft ~= g.b
    error('C4:FixedWing','Constraint reference must match the configured wing.');
end
p.P_SL = reference.motor_shaft_rating_hp;
has_pack = ~isempty(reference.installed_battery_capacity_kwh);
if has_pack
    p.battery_capacity_kwh = reference.installed_battery_capacity_kwh;
    p.battery_installed_mass_kg = reference.OEW_breakdown_lb.prop_battery/2.20462262185;
end
Wteam = J.sizing.optional_team_MTOW_target_lbf;
weights = linspace(J.constraints.wing_loading_range_psf(1)*g.S_ref, ...
    J.constraints.wing_loading_range_psf(2)*g.S_ref,A.design_constraint_wing_loading_points)';
weights = unique([weights; Wteam; reference.weight_lb]);
stall_q = 0.5*isa_atmosphere_C4(0).rho_slug_ft3*(A.landing_stall_screen_kias*1.687809857)^2;
stall_ws = stall_q*a.CLmax_landing/A.landing_stall_screen_weight_ratio;
R = J.rfp_performance_requirements;
blocks = cell(numel(weights),1);
for k = 1:numel(weights)
    W = weights(k);
    T = c4_reference_capability(J,A,g,a,p,W);
    if ~has_pack
        T.available_battery_bus_kw(:) = NaN;
        requires_pack = T.required_battery_bus_kw>0 & ...
            T.status~="UNVERIFIED_FAILED_PROP_DRAG_AND_YAW";
        T.status(requires_pack) = "NO_INSTALLED_PACK_CLOSED";
    end
    n = height(T);
    T.weight_lb = repmat(W,n,1);
    T.wing_area_ft2 = repmat(g.S_ref,n,1);
    T.wing_span_ft = repmat(g.b,n,1);
    T.wing_loading_psf = T.weight_lb/g.S_ref;
    T.span_screen_pass = repmat(g.b<R.maximum_wingspan_ft_strictly_below,n,1);
    T.provisional_landing_stall_screen_pass = T.wing_loading_psf<=stall_ws;
    buoyancy = h.buoyancy_screen(W);
    T.float_displacement_shortfall_lb = repmat(buoyancy.float_displacement_shortfall_lb,n,1);
    blocks{k} = T;
end
sweep = vertcat(blocks{:});
out = struct('data',sweep,'team_target_weight_lb',Wteam, ...
    'reference_weight_lb',reference.weight_lb,'reference_weight_converged',reference.converged, ...
    'landing_stall_screen_W_by_S_psf',stall_ws,'team_target',sweep(sweep.weight_lb==Wteam,:));
if ~isempty(output_dir)
    if ~isfolder(output_dir), mkdir(output_dir); end
    writetable(sweep,fullfile(output_dir,'constraint_weight_sweep.csv'));
end
end
