function analysis = matchingdiagram(writeResults)
%MATCHINGDIAGRAM Slide version of the Concept 3 constraint envelope.
    if nargin == 0, writeResults = true; end
    here = fileparts(mfilename('fullpath'));
    addpath(fileparts(here),'-begin');
    obj = ttpa_disciplines();
    cruise = string({obj.cons.type}) == "cruise_speed";
    assert(nnz(cruise) == 1,'CoDR:Cruise','Expected a single cruise constraint.');
    obj.cons(cruise).ktas = 150;
    settings = obj.constraint_settings;
    sweep = settings.wing_loading_range_psf;
    designSweep = linspace(sweep(1),sweep(2),settings.wing_loading_points);
    [~,wall,~,designWS,bestWP] = matching_envelope(designSweep,obj);
    % Match the full diagram's 0.90 W/P convention for the design point.
    designPoint = [designWS 0.9*bestWP];
    xmax = max([sweep(2) wall(isfinite(wall))]);
    x = unique([linspace(sweep(1),xmax,settings.wing_loading_points) wall(isfinite(wall))]);
    [limits, ~, names] = run_constraints(x,obj);
    names(cruise) = "150-KTAS cruise";
    names = replace(names,["Initial climb AEO demonstration", ...
        "5000-ft climb AEO demo (REPLACES OEI)","Balked landing AEO demonstration"], ...
        ["Electric climb (initial)","Electric climb (5,000 ft)","Balked landing (AEO)"]);
    power = ~all(isnan(limits),2);
    mid = (x(1:end-1)+x(2:end))/2;
    [fig,active,bounds] = plot_codr_envelope(x,limits(power,:),names(power), ...
        wall,"Water landing limit",mid <= wall,designPoint,'Concept 3','Sea-level shaft power', ...
        'Modeled region','on');
    analysis = struct('figure',fig,'active_constraints',active,'active_bounds',bounds, ...
        'design_point',designPoint,'WS_sweep',x,'WP_envelope',min(limits(power,:),[],1),'cruise_ktas',obj.cons(cruise).ktas);
    if writeResults
        analysis.files = export_codr_envelope(fig,here,"concept3_reduced_constraints");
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
