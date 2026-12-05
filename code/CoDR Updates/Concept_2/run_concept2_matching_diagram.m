function [files,data]=run_concept2_matching_diagram(varargin)
%RUN_CONCEPT2_MATCHING_DIAGRAM Conventional layout, source-normalized limits.
% Reuses the real demand and source APIs at the latest assessed aircraft.
% P_ref is turbine takeoff + motor peak nameplate, NOT power available in
% every phase. Curves hold the assessed source-availability fractions fixed.
% Green is a normalized static reference region, not a hardware selection,
% rerun mission, or closed-weight design. See MATCHING_DIAGRAM_METHOD.md.
    root=setup_concept2();
    study=fullfile(root,'Results','Cruise150KTAS_Coupling650_20261202');
    p=inputParser;
    p.addParameter('result_file',fullfile(study,'concept2_study.mat'),@(s)ischar(s)||isstring(s));
    p.addParameter('output_dir',fullfile(study,'MatchingDiagram'),@(s)ischar(s)||isstring(s));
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
    trialWS=W/ratings.S_ref;
    wall=Inf;
    for k=1:numel(o.cons)
        if string(o.cons(k).type)=="landing", wall=min(wall,constraint_landing(o,k)); end
    end
    spanWall=W*o.geom.AR/cfg.span_limit_ft^2;
    sweep=reshape(A.wing_loading,1,[]);
    bounds=[wall,spanWall,spanWall*(1+1e-8),wall*(1-1e-8)];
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
    mask=data.geometry_ok & ~unknown & isfinite(envelope) & envelope>0;
    [~,trial]=min(abs(sweep-trialWS));
    assert(abs(sweep(trial)-trialWS)<1e-10);
    % Independent verification against the already assessed single aircraft.
    for k=find(power)'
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
    out=char(A.output_dir); if ~isfolder(out), mkdir(out); end
    files=struct('png',fullfile(out,'concept2_matching_diagram.png'), ...
        'pdf',fullfile(out,'concept2_matching_diagram.pdf'), ...
        'fig',fullfile(out,'concept2_matching_diagram.fig'), ...
        'csv',fullfile(out,'concept2_matching_diagram_data.csv'), ...
        'mat',fullfile(out,'concept2_matching_diagram_data.mat'));
    visible='off'; if A.visible, visible='on'; end
    fig=figure('Color','w','Position',[60,60,1400,940],'Visible',visible);
    ax=axes(fig,'Position',[.075,.19,.90,.70]); hold(ax,'on');
    fill_bands(ax,sweep,envelope,mask);
    selected=["Takeoff","ROC AEO SL","ROC AEO 10k", ...
        "Assisted go-around rate","Cruise Speed","Electric departure OEI"];
    labels=["Water takeoff (model surrogate)","2,000-fpm sea-level climb (AEO)", ...
        "500-fpm climb at 10,000 ft (AEO)","Assisted go-around (750 fpm)", ...
        "180-KTAS cruise at 10,000 ft","Electric departure OEI (1% gradient)"];
    colors=[.16,.43,.85; .91,.32,.10; .89,.65,.08; .54,.19,.83; .28,.61,.22; .08,.56,.64];
    other=power & ~ismember(data.names,selected);
    firstOther=true;
    for k=find(other)'
        y=limits(k,:); y(~isfinite(y)|~data.geometry_ok)=NaN;
        h=plot(ax,sweep,y,'Color',[.72,.73,.76],'LineWidth',.85);
        if firstOther
            h.DisplayName='Other active power constraints'; firstOther=false;
        else, h.HandleVisibility='off'; end
    end
    ymax=12;
    for k=1:numel(selected)
        ix=find(data.names==selected(k),1);
        assert(~isempty(ix),'Requested condition missing from the active model.');
        y=limits(ix,:); y(~isfinite(y))=NaN;
        plot(ax,sweep,y,'Color',colors(k,:),'LineWidth',1.8,'DisplayName',labels(k));
        finite=y(isfinite(y));
        if ~isempty(finite), ymax=max(ymax,2*ceil(1.05*max(finite)/2)); end
    end
    ymax=min(ymax,24);
    envelopePlot=envelope; envelopePlot(~data.geometry_ok)=NaN;
    plot(ax,sweep,envelopePlot,'k--','LineWidth',1.3,'DisplayName','Envelope of all active power constraints');
    xline(ax,wall,'--','Color',[.36,.36,.36],'LineWidth',1.5, ...
        'DisplayName',sprintf('Landing W/S limit: %.2f lb/ft^2',wall));
    xline(ax,spanWall,':','Color',[.40,.40,.40],'LineWidth',1.5, ...
        'DisplayName',sprintf('65-ft span boundary: %.2f lb/ft^2',spanWall));
    candidates=find(mask);
    if ~isempty(candidates)
        [~,best]=max(envelope(candidates)); best=candidates(best);
        plot(ax,sweep(best),envelope(best),'p','MarkerSize',13, ...
            'MarkerFaceColor',[1,.83,.10],'MarkerEdgeColor','k', ...
            'DisplayName','Highest sampled reference W/P');
        data.best_sampled_reference_WS=sweep(best);
        data.best_sampled_reference_WP=envelope(best);
    end
    closureLabel='weight not closed';
    if r.mass_closed, closureLabel='numerically mass closed'; end
    plot(ax,trialWS,actualWP,'d','MarkerSize',10,'MarkerFaceColor',[.22,.15,.87], ...
        'MarkerEdgeColor',[.22,.15,.87],'DisplayName',['Latest assessed candidate (',closureLabel,')']);
    grid(ax,'on'); box(ax,'on');
    ax.FontName='Arial'; ax.FontSize=11; ax.LineWidth=.9;
    ax.GridAlpha=.20; ax.TickDir='in';
    xlim(ax,[min(sweep),max(sweep)]); ylim(ax,[0,ymax]);
    xlabel(ax,'Wing loading W/S [lb/ft^2]','FontSize',13);
    ylabel(ax,'Reference power loading W/P_{ref} [lb/hp]','FontSize',13);
    title(ax,'Concept 2 Seaplane Matching Diagram','FontSize',16,'FontWeight','bold');
    subtitle(ax,sprintf('W = %.0f lb | S = %.1f ft^2 | P_{ref} = %.0f + %.0f = %.0f hp', ...
        W,ratings.S_ref,o.prop.P_turbine_TO,o.prop.P_motor_peak,Pref),'FontSize',11);
    legend(ax,'Location','northeast','FontSize',9,'Interpreter','tex','Box','on');
    annotation(fig,'textbox',[.075,.035,.90,.11],'String',{ ...
        'P_{ref} = turbine takeoff + motor peak nameplate. Each curve uses only the sources permitted in that condition.', ...
        'Green: normalized static power and geometry region, holding assessed availability fractions fixed. Turbines are not resized.', ...
        sprintf('%s: calculated budget %.0f lb at %.0f-lb trial. Mission/SOC and mass closure are not rerun across the sweep.', ...
        upper(closureLabel),r.estimated_takeoff_mass_lb,W)},'EdgeColor','none','FontName','Arial', ...
        'FontSize',10,'Interpreter','tex','VerticalAlignment','middle');
    exportgraphics(fig,files.png,'Resolution',180);
    exportgraphics(fig,files.pdf,'ContentType','vector');
    savefig(fig,files.fig);
    save(files.mat,'data');
    [i,j]=ndgrid(1:numel(data.names),1:numel(sweep));
    rows=table(data.names(i(:)),data.sources(i(:)),reshape(sweep(j(:)),[],1), ...
        data.required_hp(:),data.available_hp(:),alpha(:),limits(:), ...
        data.status(:),'VariableNames',{'Condition','Source','WS_lb_ft2', ...
        'Required_propeller_hp','Available_propeller_hp','Available_fraction_of_Pref', ...
        'Reference_WP_limit_lb_hp','Actual_installation_status'});
    writetable(rows,files.csv);
    if ~A.visible, close(fig); end
    fprintf('Matching diagram: %s\n',files.png);
    fprintf('Verified %d power conditions at %d wing loadings; actual point W/S %.4f, W/P_ref %.4f.\n', ...
        sum(power),numel(sweep),trialWS,actualWP);
end

function fill_bands(ax,x,y,mask)
    edges=diff([false,mask,false]); starts=find(edges==1); stops=find(edges==-1)-1;
    first=true;
    for k=1:numel(starts)
        ix=starts(k):stops(k);
        if numel(ix)<2, continue; end
        h=fill(ax,[x(ix),fliplr(x(ix))],[zeros(size(ix)),fliplr(y(ix))], ...
            [.86,.92,.80],'EdgeColor','none','FaceAlpha',.65);
        if first, h.DisplayName='Preliminary static reference region'; first=false;
        else, h.HandleVisibility='off'; end
    end
end
