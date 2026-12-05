function out = run_concept4_matching_diagram_208b(reference, output_dir)
%RUN_CONCEPT4_MATCHING_DIAGRAM_208B Slide version of the fixed-wing power envelope.
% The provisional landing-stall screen is separate from the power-only region.
here = fileparts(mfilename('fullpath'));
root = fileparts(here);
addpath(root,'-begin');
if nargin < 1 || isempty(reference)
    reference = run_concept4_lightweight_fixedwing([], []);
end
if nargin < 2
    output_dir = here;
end

J = jsondecode(fileread(fullfile(root, 'Concept4_reference_aircraft.json')));
A = jsondecode(fileread(fullfile(root, 'Concept4_integration_assumptions.json')));

% Reuse the same fixed-geometry capability and generator-power equations
% as the active Concept 4 constraint analysis. No coefficients are copied
% from the Concept 3 screenshot.
base = run_concept4_constraints_12500(reference, []);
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

% Recompute cruise demand and its generator screen at 150 KTAS.
% The baseline sweep supplies the same geometry, weight grid and other conditions.
cruise_ktas = 150;
alt = J.rfp_performance_requirements.cruise_capability_density_altitude_ft;
cruise_hp = nan(size(W));
cruise_bus_kw = nan(size(W));
for k = 1:numel(W)
    point = constraint_cruise_speed_C4(W(k), S, alt, cruise_ktas, aero, p.eta_p_cruise);
    if ~isempty(point)
        cruise_hp(k) = point.hp;
        cruise_bus_kw(k) = p.motor_bus_kw(point.hp);
    end
end
y_cruise = local_power_loading(W, cruise_hp);
generator_margin_kw = cr.available_generator_bus_kw(:) - cruise_bus_kw;
team_ws = base.team_target_weight_lb/S;
x_cross = [];
for k = 1:numel(x)-1
    m = generator_margin_kw(k:k+1);
    if all(isfinite(m)) && prod(m) < 0
        x_cross(end+1,1) = x(k) - m(1)*(x(k+1)-x(k))/(m(2)-m(1)); %#ok<AGROW>
    end
end
x_plot = unique([x; team_ws; x_cross]);
curves = interp1(x,[y_sl y_10k y_balked y_cruise],x_plot).';
mid = (x_plot(1:end-1)+x_plot(2:end))/2;
margin = interp1(x,generator_margin_kw,mid);
allowed = isfinite(margin) & margin >= -1e-7 & mid <= team_ws;
names = ["2,000-fpm climb (SL)" "500-fpm climb (10,000 ft)" ...
    "Balked landing (AEO demo)" "150-KTAS cruise"];
labels = ["12,500-lb team limit" repmat("Cruise generator limit",1,numel(x_cross))];
continuousMotorHp = reference.motor_shaft_rating_hp*p.motor_continuous_fraction;
designPoint = [reference.weight_lb/S reference.weight_lb/continuousMotorHp];
[fig,active,bounds] = plot_codr_envelope(x_plot,curves,names,[team_ws; x_cross], ...
    labels,reshape(allowed,1,[]),designPoint,'Concept 4','Continuous motor shaft power','Power-only region','on');
out = struct('figure',fig,'active_constraints',active,'active_bounds',bounds, ...
    'design_point',designPoint,'WS_sweep',x_plot,'WP_envelope',min(curves,[],1),'cruise_ktas',cruise_ktas);
if ~isempty(output_dir)
    out.files = export_codr_envelope(fig,output_dir,"concept4_reduced_constraints");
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

function [fig, active, activeBounds] = plot_codr_envelope(x, curves, names, ...
        bounds, boundNames, allowed, designPoint, chartTitle, powerBasis, regionName, visible)
% Plot the lower envelope of the sampled constraints on eligible intervals.
% Insert exact crossings of the linearly interpolated curves.
    x = x(:).';
    assert(size(curves,2) == numel(x) && numel(allowed) == numel(x)-1);
    extra = [];
    for i = 1:size(curves,1)-1
        for j = i+1:size(curves,1)
            difference = curves(i,:) - curves(j,:);
            left = difference(1:end-1);
            right = difference(2:end);
            crossings = allowed & isfinite(left) & isfinite(right) & sign(left).*sign(right) < 0;
            widths = diff(x);
            extra = [extra, x(find(crossings)) + widths(crossings) .* ...
                abs(left(crossings))./(abs(left(crossings)) + abs(right(crossings)))]; %#ok<AGROW>
        end
    end
    xx = unique([x, extra]);
    middle = (xx(1:end-1) + xx(2:end))/2;
    interval = discretize(middle, x);
    [top, driver] = min(interp1(x, curves.', middle), [], 2, 'omitnan');
    top = top(:).';
    driver = driver(:).';
    valid = allowed(interval) & isfinite(top) & top > 0;
    assert(any(valid), 'CoDR:EmptyEnvelope', 'No positive envelope is available in the modeled band.');
    power = interp1(x, curves.', xx).';

    fig = figure('Name',chartTitle,'Color','w','Position',[80 80 1000 650],'Visible',visible);
    ax = axes(fig,'Position',[.12 .28 .83 .55],'FontName','Arial', ...
        'FontSize',18,'LineWidth',1.15,'Box','on','Layer','top','TickDir','out', ...
        'GridAlpha',.16,'XColor',[.16 .20 .24],'YColor',[.16 .20 .24]);
    hold(ax,'on');
    grid(ax,'on');

    % Trace the shaded region with the exact same endpoints used for the lines.
    change = diff([false valid false]);
    starts = find(change == 1);
    ends = find(change == -1) - 1;
    height = [];
    for k = 1:numel(starts)
        sections = starts(k):ends(k);
        ix = sub2ind(size(power),driver(sections),sections);
        iy = sub2ind(size(power),driver(sections),sections+1);
        xp = reshape([xx(sections); xx(sections+1)],1,[]);
        yp = reshape([power(ix); power(iy)],1,[]);
        height = [height, yp]; %#ok<AGROW>
        h = patch(ax,[xp fliplr(xp)],[yp zeros(size(yp))],[.87 .93 .89], ...
            'EdgeColor','none','DisplayName',regionName);
        if k > 1, h.HandleVisibility = 'off'; end
    end

    palette = [.13 .39 .66; .71 .28 .12; .38 .25 .56; .08 .46 .39; .55 .27 .42];
    indices = unique(driver(valid),'stable');
    active = string(names(indices));
    for i = 1:numel(indices)
        k = indices(i);
        segments = find(valid & driver == k);
        xLine = reshape([xx(segments);xx(segments+1);nan(size(segments))],1,[]);
        yLine = reshape([power(k,segments);power(k,segments+1);nan(size(segments))],1,[]);
        color = palette(mod(i-1,size(palette,1))+1,:);
        name = char(names(k));
        if contains(name,'cruise','IgnoreCase',true)
            color = [.08 .46 .39];
        elseif contains(name,'takeoff','IgnoreCase',true)
            color = [.13 .39 .66];
        elseif contains(name,'climb','IgnoreCase',true)
            color = [.71 .28 .12];
        end
        plot(ax,xLine,yLine,'Color',color,'LineWidth',3,'DisplayName',name);
    end

    activeBounds = strings(1,0);
    for k = 1:numel(bounds)
        [distance, ix] = min(abs(xx-bounds(k)));
        if distance > 1e-7 || ~any(ix == [starts,ends+1]), continue; end
        intervalIdx = max(1,ix-1):min(ix,numel(valid));
        intervalIdx = intervalIdx(valid(intervalIdx));
        y = power(driver(intervalIdx(1)),ix);
        plot(ax,[xx(ix) xx(ix)],[0 y],'--','Color',[.28 .32 .38], ...
            'LineWidth',2.1,'DisplayName',boundNames(k));
        activeBounds(end+1) = boundNames(k); %#ok<AGROW>
    end

    validateattributes(designPoint,{'numeric'},{'size',[1 2],'finite','positive'});
    plot(ax,designPoint(1),designPoint(2),'d','LineStyle','none', ...
        'MarkerSize',12,'MarkerFaceColor',[.20 .15 .53],'MarkerEdgeColor','w', ...
        'LineWidth',1.5,'DisplayName','Design point');

    first = min(xx(starts(1)),designPoint(1));
    last = max(xx(ends(end)+1),designPoint(1));
    padding = .085*(last-first);
    xlim(ax,[max(0,first-padding) last+padding]);
    ylim(ax,[0 1.20*max([height designPoint(2)])]);
    xlabel(ax,'Wing loading, W/S (lbf/ft^2)','FontSize',19);
    ylabel(ax,'Power loading, W/P (lbf/hp)','FontSize',19);
    title(ax,chartTitle,'FontSize',25,'FontWeight','bold');
    subtitle(ax,"150-KTAS cruise case  |  "+powerBasis,'FontSize',16,'Color',[.25 .30 .35]);
    lg = legend(ax,'Location','southoutside','NumColumns',2,'FontSize',16, ...
        'Box','off','Interpreter','none');
    ax.Position = [.12 .28 .83 .55];
    lg.Units = 'normalized';
    drawnow;
    lg.Position(1:2) = [.535-lg.Position(3)/2 .048];
end

function files = export_codr_envelope(fig, folder, stem)
    if ~isfolder(folder), mkdir(folder); end
    files = struct('png',fullfile(folder,stem+".png"),'svg',fullfile(folder,stem+".svg"));
    exportgraphics(fig,files.png,'Padding','figure','Width',1600,'Height',1040,'Units','pixels');
    exportgraphics(fig,files.svg,'ContentType','vector','Padding','figure');
end
