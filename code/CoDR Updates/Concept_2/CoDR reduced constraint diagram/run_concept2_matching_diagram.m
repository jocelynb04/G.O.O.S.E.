function [files,data]=run_concept2_matching_diagram(varargin)
%RUN_CONCEPT2_MATCHING_DIAGRAM Slide version using the assessed source contexts.
    here=fileparts(mfilename('fullpath'));
    addpath(fileparts(here),'-begin');
    root=setup_concept2();
    snapshot=fullfile(root,'Results','Cruise150KTAS_Coupling650_20261202','concept2_study.mat');
    if ~isfile(snapshot)
        snapshot=fullfile(root,'Results','Cruise150KTAS','concept2_study.mat');
    end
    p=inputParser;
    p.addParameter('result_file',snapshot,@(s)ischar(s)||isstring(s));
    p.addParameter('output_dir',here,@(s)ischar(s)||isstring(s));
    p.addParameter('visible',false,@islogical);
    p.addParameter('wing_loading',linspace(15,45,241), ...
        @(x)isnumeric(x)&&isvector(x)&&numel(x)>1&&all(isfinite(x))&&all(x>0));
    p.parse(varargin{:}); A=p.Results;
    saved=load(A.result_file,'result'); r=saved.result;
    assert(isfield(r.assessment,'last_assessment'), ...
        'run_concept2_matching_diagram:Assessment','Saved study needs an assessed candidate.');
    a=r.assessment.last_assessment; ratings=a.ratings; W=r.W_TO;
    [o,~,cfg]=build_concept2_study(r.assumptions,r.engine_id);
    o.geom.W_TO=W; o.geom.S_ref=ratings.S_ref;
    o.prop.P_motor_peak=ratings.P_motor_peak;
    o.prop.P_motor_continuous=ratings.P_motor_continuous;
    o.prop.P_inverter_rated_kW=ratings.P_inverter_rated_kW;
    o.wts.E_battery_nominal_kWh=ratings.E_battery_nominal_kWh;
    xs=a.mission.contexts;
    for k=1:numel(xs), xs{k}.E_battery_nominal_kWh=ratings.E_battery_nominal_kWh; end
    cruise=string({o.cons.type}) == "cruise_speed" & string({o.cons.name}) == "Cruise Speed";
    assert(nnz(cruise)==1,'CoDR:Cruise','Expected a single cruise constraint.');
    o.cons(cruise).ktas=150;
    trialWS=W/ratings.S_ref;
    wall=Inf;
    for k=1:numel(o.cons)
        if string(o.cons(k).type)=="landing", wall=min(wall,constraint_landing(o,k)); end
    end
    sweep=reshape(A.wing_loading,1,[]);
    bounds=[wall,wall*(1-1e-8)];
    bounds=bounds(bounds>=min(sweep)&bounds<=max(sweep));
    sweep=unique([sweep,trialWS,bounds]);
    data=source_constraint_diagram_data(o,W,xs,sweep,cfg.span_limit_ft);
    Pref=o.prop.P_turbine_TO+o.prop.P_motor_peak;
    actualWP=W/Pref;
    % The classical relation is W/P_ref <= alpha/(P_required/W).
    % alpha is phase-available propeller-input hp / installed reference hp.
    % It retains source restrictions, OEI loss, altitude lapse, battery,
    % inverter, SOC, accessories, shaft loss, duration and gearbox ceilings.
    alpha=data.available_hp/Pref;
    limits=alpha./(data.required_hp/W);
    power=data.types~="landing";
    envelope=min(limits(power,:),[],1);
    unknown=any(isnan(limits(power,:)),1)|data.unknown;
    envelope(unknown)=NaN;
    [~,trial]=min(abs(sweep-trialWS));
    assert(abs(sweep(trial)-trialWS)<1e-10);
    % The assessed cruise used its original speed. Check other conditions
    % against the snapshot and verify the changed cruise at its actual speed.
    demand=constraint_demand(trialWS,o,find(cruise));
    assert(demand.speed_ktas==150);
    assert(abs(data.required_hp(cruise,trial)-W*demand.hp_per_lbf)<1e-7);
    for k=find(power & ~cruise(:))'
        assert(abs(data.required_hp(k,trial)-a.report(k).required_hp)<1e-7);
        assert(abs(data.available_hp(k,trial)-a.report(k).available_hp)<1e-7);
    end
    % At the ACTUAL installed loading, normalized boundaries must give the
    % same pass/fail result as direct evaluation of every fixed installation.
    predicted=data.geometry_ok & ~unknown & actualWP<=envelope+1e-10;
    assert(isequal(predicted,data.current_installation_pass), ...
        'run_concept2_matching_diagram:Normalization','Reference limits disagree with source checks.');
    data.reference_power_hp=Pref;
    data.reference_power_definition="turbine takeoff nameplate + motor peak nameplate";
    data.reference_WP_limits=limits; data.reference_envelope=envelope;
    data.reference_actual_WP=actualWP; data.trial_WS=trialWS;
    data.reference_available_fraction=alpha;
    data.metadata=struct('source_result_file',string(A.result_file), ...
        'weight_closed',logical(r.mass_closed),'static_reference_only',true, ...
        'mission_recomputed_across_sweep',false, ...
        'power_basis',data.reference_power_definition, ...
        'interpretation',"Fixed availability fractions; not catalog resizing or a motor-only sizing region");
    data.normalization_verified=true;

    names=data.names;
    names(cruise)="150-KTAS cruise";
    names(names=="Electric scheduled climb")="Electric climb";
    names=replace(names,["ROC AEO SL","ROC AEO 10k","ROC OEI SL","Takeoff", ...
        "Assisted go-around rate"],["2,000-fpm climb (SL)","500-fpm climb (10,000 ft)", ...
        "OEI climb (SL)","Water takeoff","Assisted go-around"]);
    midpoint=(sweep(1:end-1)+sweep(2:end))/2;
    allowed=midpoint<=wall & ~unknown(1:end-1) & ~unknown(2:end);
    visible='off';
    if A.visible, visible='on'; end
    data.design_point=[trialWS actualWP];
    [fig,data.active_constraints,data.active_bounds]=plot_codr_envelope(sweep, ...
        limits(power,:),names(power),wall,"Water landing limit", ...
        allowed,data.design_point,'Concept 2','Turbine takeoff + peak motor power','Modeled region',visible);
    data.figure=fig;
    data.cruise_ktas=demand.speed_ktas;
    files=export_codr_envelope(fig,A.output_dir,"concept2_reduced_constraints");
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
