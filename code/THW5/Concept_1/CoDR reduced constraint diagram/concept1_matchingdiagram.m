function analysis = concept1_matchingdiagram(writeResults)
%CONCEPT1_MATCHINGDIAGRAM Slide version of the Concept 1 constraint envelope.
if nargin == 0, writeResults = true; end
here = fileparts(mfilename('fullpath'));
addpath(fullfile(fileparts(here),'Jason_Edits'),'-begin');
setup_jason_edits();
J = jsondecode(fileread(concept1_requirements_path()));
obj = concept1_disciplines();
cruise = string({obj.cons.type}) == "cruise_speed";
assert(nnz(cruise) == 1,'CoDR:Cruise','Expected a single cruise constraint.');
obj.cons(cruise).ktas = 150;
W0 = J.analysis_design.takeoff_weight_lbf;
S = obj.geom.S_ref;
WS = W0/S;
designPoint = [WS W0/obj.prop.P_SL];
[~,landingWall,~,~,~,detail] = concept1_matching_envelope(WS,obj);
curveIds = find(detail.is_curve);
% The sweep changes only wing area at fixed AR, retaining the imported
% tails, body, nacelles and floats. At WS the shape matches the input model.
settings = J.constraints;
range = settings.wing_loading_range_psf;
sweep = unique([linspace(range(1),range(2),settings.wing_loading_points),landingWall,WS]);
curves = zeros(numel(curveIds),numel(sweep));
env = zeros(size(sweep));
for k = 1:numel(sweep)
    obj.geom.S_ref = W0/sweep(k);
    [env(k),~,~,~,~,d] = concept1_matching_envelope(sweep(k),obj);
    curves(:,k) = d.WP_all(curveIds);
end
obj.geom.S_ref = S;

names = detail.names(curveIds);
names(names=="ROC 2000 ft/min at MSL")="Turboprop climb (2,000 ft/min)";
names(cruise(curveIds)) = "150-KTAS cruise";
names = replace(names,["Best ROC ","ROC "," at MSL"," at 10,000 ft DA", ...
    "Water takeoff, 50 ft obstacle in 2000 ft"],["","Turboprop climb "," (sea level)"," (10,000 ft)","Water takeoff"]);
assert(any(abs(detail.wall_each(strcmp(string({obj.cons.type}),"water_landing"))-landingWall)<1e-8), ...
    "The water landing condition must set the landing limit.");
mid = (sweep(1:end-1)+sweep(2:end))/2;
allowed = mid <= landingWall;
[fig,active,bounds] = plot_codr_envelope(sweep,curves,names,landingWall, ...
    "Water landing limit",allowed,designPoint,'Concept 1', ...
    'Rated turbine power','Modeled region','on');
analysis = struct('figure',fig,'active_constraints',active,'active_bounds',bounds, ...
    'design_point',designPoint,'WS_sweep',sweep,'WP_envelope',env,'cruise_ktas',obj.cons(cruise).ktas);
if writeResults
    analysis.files = export_codr_envelope(fig,here,"concept1_reduced_constraints");
end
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
