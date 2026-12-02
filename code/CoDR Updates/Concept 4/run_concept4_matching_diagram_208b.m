function out = run_concept4_matching_diagram_208b(reference, output_dir)
%RUN_CONCEPT4_MATCHING_DIAGRAM_208B Concept-3-style W/S vs. W/P diagram.
%
% This diagram uses Concept 4's real capability/constraint functions and
% published Cessna 208B Grand Caravan EX Amphibian comparison data.
%
% IMPORTANT QUALIFICATIONS
%  * The sweep varies gross weight at the FIXED 279-ft^2 Concept 4 wing.
%    It is a fixed-geometry weight sweep, not an independently optimized
%    variable-wing-area matching study.
%  * Shading represents a PRELIMINARY POWER-ONLY ENVELOPE up to the
%    12,500-lb team target, subject to the 180-KTAS generator screen.
%    The provisional 75-KIAS stall screen is shown separately.
%    The active Wipline 8750 floats fail the RFP buoyancy requirement.
%  * Water-takeoff resistance/acceleration is not yet validated; therefore
%    no water-takeoff distance curve is fabricated.
%  * Balked landing is an AEO water-gear-up DEMONSTRATION using the
%    integration-assumptions ROC and provisional flap drag increments.
%
% Run from the Concept 4 folder (e.g., code/CoDR Updates/Concept 4):
%   out = run_concept4_matching_diagram_208b();
% Or suppress file output:
%   out = run_concept4_matching_diagram_208b([], '');
%
root = fileparts(mfilename('fullpath'));
if nargin < 1 || isempty(reference)
    reference = run_concept4_lightweight_fixedwing([], []);
end
if nargin < 2
    output_dir = fullfile(root, 'results', 'reference_208b');
end

J = jsondecode(fileread(fullfile(root, 'Concept4_reference_aircraft.json')));
A = jsondecode(fileread(fullfile(root, 'Concept4_integration_assumptions.json')));

% Reuse the same fixed-geometry capability and generator-power equations
% as the active Concept 4 constraint analysis. No coefficients are copied
% from the Concept 3 screenshot.
<<<<<<< HEAD
base = run_concept4_constraints_12500(reference, []);
=======
base = run_concept4_constraints_12500(reference, output_dir);
>>>>>>> c2e2a1328335318faa331e21eb078452d5d4e123
T = base.data;

% Each row of the existing sweep represents a different gross weight at
% fixed wing area. All three performance conditions share these weights.
cr = sortrows(T(T.condition == "cruise_180ktas", :), 'wing_loading_psf');
sl = sortrows(T(T.condition == "climb_sea_level", :), 'wing_loading_psf');
c10 = sortrows(T(T.condition == "climb_10000ft", :), 'wing_loading_psf');
if isempty(cr) || height(sl) ~= height(cr) || height(c10) ~= height(cr)
    error('C4:MatchingDiagram', 'The constraint sweep is missing required conditions.');
end
x = cr.wing_loading_psf(:);
W = cr.weight_lb(:);
S = cr.wing_area_ft2(1);
if any(abs(sl.wing_loading_psf-x) > 1e-8) || ...
        any(abs(c10.wing_loading_psf-x) > 1e-8)
    error('C4:MatchingDiagram', 'The constraint weight samples are inconsistent.');
end

% Required POWER LOADING W/P in lb/shaft horsepower. The permissible W/P
% is at or BELOW each curve. This is not power-to-weight (P/W).
y_sl = local_power_loading(W, sl.required_motor_shaft_hp);
y_10k = local_power_loading(W, c10.required_motor_shaft_hp);
y_cruise = local_power_loading(W, cr.required_motor_shaft_hp);

% Preliminary AEO balked-landing demonstration, water gear retracted.
% The ROC is from integration assumptions, NOT a verified RFP threshold.
p = SeaplaneProp_Concept4(J);
g = SeaplaneGeom(J, p);
aero = SeaplaneAero_Concept4(J, g);
if abs(S-g.S_ref) > 1e-8
    error('C4:MatchingDiagram', 'Reference geometry differs from the sweep.');
end
balked_roc_fpm = A.balked_landing_climb_fpm;
y_balked = nan(size(x));
for k = 1:numel(x)
    hp = local_balked_landing_hp(W(k), S, aero, p.eta_p_climb, ...
        balked_roc_fpm, A.design_constraint_speed_samples);
    y_balked(k) = local_power_loading(W(k), hp);
end

% Generator capacity is independent of installed motor power.
% The shaded region is restricted by generator-only 180-KTAS capability,
% but NOT by the separate provisional landing-stall limit.
generator_margin_kw = cr.available_generator_bus_kw(:) - ...
    cr.required_motor_bus_kw(:);
cruise_generator_ok = isfinite(generator_margin_kw) & ...
    generator_margin_kw >= -1e-7;
stall_ws = base.landing_stall_screen_W_by_S_psf;
team_ws = base.team_target_weight_lb/S;
envelope = min([y_sl, y_10k, y_balked, y_cruise], [], 2);
shade_ok = isfinite(envelope) & envelope > 0 & ...
    cruise_generator_ok & x <= team_ws;
combined_screen_ok = shade_ok & x <= stall_ws;

% Subdivide at the exact team-weight boundary, rather than stopping at
% the last sampled x value. Include zero crossings of the generator
% margin so no infeasible intervals are accidentally shaded.
x_right = min(team_ws, max(x));
x_left = min(x);
if x_right <= x_left
    error('C4:MatchingDiagram', 'Team target is outside the sweep range.');
end
x_break = [x(x >= x_left & x <= x_right); x_left; x_right];
for k = 1:numel(x)-1
    m1 = generator_margin_kw(k);
    m2 = generator_margin_kw(k+1);
    if ~isfinite(m1) || ~isfinite(m2), continue; end
    if m1*m2 < 0
        xc = x(k) - m1*(x(k+1)-x(k))/(m2-m1);
        if xc > x_left && xc < x_right
            x_break(end+1,1) = xc;
        end
    end
end
x_fill = unique(sort(x_break(:)));
y_fill = interp1(x, envelope, x_fill, 'linear');
mid = (x_fill(1:end-1)+x_fill(2:end))/2;
mid_y = interp1(x, envelope, mid, 'linear');
mid_margin = interp1(x, generator_margin_kw, mid, 'linear');
interval_ok = isfinite(mid_y) & mid_y > 0 & ...
    isfinite(mid_margin) & mid_margin >= -1e-7;

fig = figure('Name', 'Concept 4 Seaplane Matching Diagram', ...
<<<<<<< HEAD
    'Color', 'w', 'Position', [80 80 1170 700]);
=======
    'Visible', 'off', 'Color', 'w', 'Position', [80 80 1170 700]);
>>>>>>> c2e2a1328335318faa331e21eb078452d5d4e123
ax = axes(fig);
hold(ax, 'on');
set(ax, 'FontName', 'Arial', 'FontSize', 12, 'LineWidth', 1, ...
    'Box', 'on', 'Layer', 'top');
grid(ax, 'on');
ax.GridAlpha = 0.20;

% Shade the preliminary power-only region with exact segment endpoints.
% In particular, a passing region reaches the 12,500-lb target line.
h_shade = patch(ax, nan, nan, [0.82 0.91 0.81], ...
    'EdgeColor', 'none', 'FaceAlpha', 0.70);
edge = diff([false; interval_ok(:); false]);
starts = find(edge == 1);
stops = find(edge == -1) - 1;
for seg = 1:numel(starts)
    ii = starts(seg):(stops(seg)+1);
    xx = x_fill(ii);
    yy = y_fill(ii);
    if numel(xx) < 2 || any(~isfinite(yy)), continue; end
    patch(ax, [xx; flipud(xx)], [zeros(size(xx)); flipud(yy)], ...
        [0.82 0.91 0.81], 'EdgeColor', 'none', 'FaceAlpha', 0.70, ...
        'HandleVisibility', 'off');
end

% Matching-diagram curves: each is derived from the current Concept 4
% model. Colors/layout are similar to Concept 3, not its aircraft data.
h_sl = plot(ax, x, y_sl, '-', 'Color', [0.90 0.43 0.13], 'LineWidth', 2.0);
h_10k = plot(ax, x, y_10k, '-', 'Color', [0.85 0.68 0.07], 'LineWidth', 2.0);
h_balked = plot(ax, x, y_balked, '-', 'Color', [0.58 0.28 0.76], 'LineWidth', 2.0);
h_cruise = plot(ax, x, y_cruise, '-', 'Color', [0.27 0.63 0.30], 'LineWidth', 2.0);

% Not a water-takeoff-performance estimate: deliberately no visible curve.
h_water = plot(ax, nan, nan, '--', 'Color', [0.21 0.53 0.86], ...
    'LineWidth', 2.0);

h_stall = xline(ax, stall_ws, '--', 'Color', [0.25 0.25 0.25], ...
    'LineWidth', 1.5);
team_ws = base.team_target_weight_lb/S;
h_team = xline(ax, team_ws, ':', 'Color', [0.40 0.40 0.40], ...
    'LineWidth', 1.6);

% Published Grand Caravan EX Amphibian comparator (PT6A-140, NOT the
% Concept 4 PT6A-67D used to drive its conceptual turbogenerator).
% Source: Textron Aviation Grand Caravan EX Amphibian specifications:
% https://cessna.txtav.com/turboprop/grand-caravan-ex
cessna_weight_lb = 9062;
cessna_wing_area_ft2 = 279;
cessna_shaft_hp = 867;
cessna_ws = cessna_weight_lb/cessna_wing_area_ft2;
cessna_wp = cessna_weight_lb/cessna_shaft_hp;
h_cessna = plot(ax, cessna_ws, cessna_wp, 'o', ...
    'MarkerSize', 10, 'LineWidth', 2, 'Color', [0.73 0.15 0.16], ...
    'MarkerFaceColor', 'w');

% Installed motor CONTINUOUS rating gives a legitimate C4 design W/P
% marker. Using total peak power would misleadingly raise the rating.
continuous_motor_hp = reference.motor_shaft_rating_hp * p.motor_continuous_fraction;
if ~(isfinite(continuous_motor_hp) && continuous_motor_hp > 0)
    error('C4:MatchingDiagram', 'Invalid installed continuous motor rating.');
end
design_ws = reference.weight_lb/S;
design_wp = reference.weight_lb/continuous_motor_hp;
h_design = plot(ax, design_ws, design_wp, 'd', ...
    'MarkerSize', 10, 'LineWidth', 1.5, 'Color', [0.22 0.18 0.90], ...
    'MarkerFaceColor', [0.22 0.18 0.90]);

xlabel(ax, 'Wing loading W/S [lb/ft^2]');
ylabel(ax, 'Power loading W/P [lb/shp]');
title(ax, 'Concept 4 Seaplane Matching Diagram — Cessna 208B Comparator', ...
    'FontWeight', 'bold');
xlim(ax, [min(x), max(x)]);
positive_y = [y_sl; y_10k; y_balked; y_cruise; cessna_wp; design_wp];
positive_y = positive_y(isfinite(positive_y) & positive_y > 0);
if ~isempty(positive_y)
    ylim(ax, [0, 1.18*max(positive_y)]);
end

legend(ax, [h_shade, h_water, h_sl, h_10k, h_balked, h_cruise, ...
    h_stall, h_team, h_cessna, h_design], { ...
    'Preliminary power-only region', ...
    'Water takeoff: UNVERIFIED (no curve)', ...
    '2,000-fpm sea-level climb (AEO)', ...
    '500-fpm climb at 10,000 ft (AEO)', ...
    sprintf('Balked landing AEO demo (%g fpm)', balked_roc_fpm), ...
    '180-KTAS cruise at 10,000 ft', ...
    'Provisional 75-KIAS landing-stall screen', ...
    '12,500-lb team target', ...
    'Cessna 208B EX Amphibian (published)', ...
    'Concept 4 design point (continuous motors)'}, ...
    'Location', 'northeast', 'FontSize', 9, 'Box', 'on');

out = struct();
out.figure = fig;
out.reference_weight_lb = reference.weight_lb;
out.design_wing_loading_psf = design_ws;
out.design_power_loading_lb_per_shp = design_wp;
out.comparator = struct('name', 'Cessna 208B Grand Caravan EX Amphibian', ...
    'weight_lb', cessna_weight_lb, 'wing_area_ft2', cessna_wing_area_ft2, ...
    'shaft_hp', cessna_shaft_hp, 'wing_loading_psf', cessna_ws, ...
    'power_loading_lb_per_shp', cessna_wp);
out.provisional_stall_wing_loading_psf = stall_ws;
out.power_only_region_exists_on_sweep = any(interval_ok);
out.team_target_wing_loading_psf = team_ws;
out.note = ['Fixed-area gross-weight sweep; preliminary power-only region ' ...
    'extends up to the team target where generator-limited cruise passes. ' ...
<<<<<<< HEAD
    'Stall screening is separate; water takeoff and float buoyancy remain open.'];
=======
    'Stall screening is separate; water takeoff is unverified and the active floats fail the buoyancy screen.'];
>>>>>>> c2e2a1328335318faa331e21eb078452d5d4e123
out.data = table(x, W, y_sl, y_10k, y_balked, y_cruise, ...
    cruise_generator_ok, combined_screen_ok, shade_ok, ...
    'VariableNames', {'wing_loading_psf','weight_lb', ...
    'Wp_2000fpm_SL_lb_shp','Wp_500fpm_10k_lb_shp', ...
    'Wp_balked_landing_demo_lb_shp','Wp_180KTAS_10k_lb_shp', ...
    'generator_only_180KTAS_pass','power_only_stall_screen_pass', ...
    'power_only_screen_pass'});

if ~isempty(output_dir)
    if ~isfolder(output_dir), mkdir(output_dir); end
    exportgraphics(fig, fullfile(output_dir, 'concept4_matching_208b.png'), ...
        'Resolution', 250);
    savefig(fig, fullfile(output_dir, 'concept4_matching_208b.fig'));
    writetable(out.data, fullfile(output_dir, 'concept4_matching_208b.csv'));
end
end

function wp = local_power_loading(W, hp)
wp = nan(size(W));
valid = isfinite(W) & isfinite(hp) & hp > 0;
wp(valid) = W(valid)./hp(valid);
end

function hp_best = local_balked_landing_hp(W, S, aero, eta_prop, roc_fpm, n)
% Provisional water-gear-up, landing-flap AEO acceleration-free climb screen.
% This DOES NOT verify balked-landing distances or battery peak duration.
atm = isa_atmosphere_C4(0);
rho = atm.rho_slug_ft3;
kt_to_fts = 1.687809857;
cl_margin = aero.CLmax_landing-aero.CL_stall_margin;
if cl_margin <= 0, hp_best = NaN; return; end
vs = sqrt(2*W/(rho*S*cl_margin));
vmin = max(45*kt_to_fts, 1.15*vs);
vmax = max(185*kt_to_fts, vmin+50*kt_to_fts);
hp_best = inf;
for i = 1:max(3,n)
    v = vmin+(vmax-vmin)*(i-1)/(max(3,n)-1);
    q = 0.5*rho*v^2;
    cl = W/(q*S);
    state = struct('alt_ft', 0, 'ktas', v/kt_to_fts);
    pol = aero.get_config_polar(state, ...
        struct('config', 'landing_flaps_gear_up'));
    if cl > min(cl_margin,pol.CLmax), continue; end
    cd = pol.CD0 + pol.K1*cl^2;
    drag_lb = q*S*cd;
    hp = (drag_lb*v + W*roc_fpm/60)/(550*eta_prop);
    hp_best = min(hp_best,hp);
end
if ~isfinite(hp_best), hp_best = NaN; end
end
