function m=hybrid_mission_energy(obj,W_TO,demands,contexts,cfg,J)
%HYBRID_MISSION_ENERGY Size only for resolvable pack limits; report all cases.
    if isempty(demands), error('hybrid_mission_energy:DemandRequired','Supply constraint demands.'); end
    cases=hybrid_mission_schedule(obj,W_TO,cfg,J);
    scope=string(cfg.closure_scope);
    required=true(1,numel(cases)); staticRequired=true(1,numel(demands));
    if scope=="nominal"
        required=~startsWith(string({cases.name}),"repeated_") & string({cases.name})~="electric_departure_OEI";
        for k=1:numel(demands), staticRequired(k)=~demands{k}.condition.oei; end
    end
    precheck=repmat(struct('feasible',true,'category',"none",'phase',"",'reason',""),1,numel(cases));
    for k=1:numel(cases)
        precheck(k)=hybrid_source_precheck(cases(k).steps,obj,cfg);
        if ~cases(k).schedule_feasible
            precheck(k)=struct('feasible',false,'category',"source_power", ...
                'phase',"schedule",'reason',string(cases(k).schedule_reason));
        end
    end
    hard=required & ~[precheck.feasible];
    if obj.geom.b>=cfg.span_limit_ft || any(hard)
        reasons=string({cases(hard).name})+": "+string({precheck(hard).phase})+": "+string({precheck(hard).reason});
        if obj.geom.b>=cfg.span_limit_ft, reasons(end+1)="Wing span exceeds strict study limit"; end
        m=struct('capacity_independent_failure',true,'capacity_sizing_performed',false, ...
            'capacity_bracketed',false,'capacity_result_kind',"not_sized_source_or_geometry_failure", ...
            'closure_scope',scope,'reasons',reasons,'precheck',precheck);
        return
    end
    quantum=cfg.cell_series_count*cfg.battery_string_count*cfg.cell_nominal_energy_Wh/1000;
    maximum=floor(cfg.capacity_max_kWh/quantum)*quantum;
    if maximum<=0, error('hybrid_mission_energy:CapacityBound','Search bound is smaller than one pack increment.'); end
    power=hybrid_battery_power_floor(obj,W_TO,demands,contexts,cases,required,staticRequired,cfg);
    % Size from the power floor first, as in Concept 1, then validate actual
    % mission/SOC/recharge. Grow above it only when capacity verification
    % requires more; never substitute capacity for an infeasible schedule.
    low=power.minimum_nominal_kWh;
    quantizedFloor=max(quantum,hybrid_pack_quantize(low,quantum));
    high=min(maximum,quantizedFloor);
    floorFeasible=false;
    while true
        [ok,outs,~,~,~]=trial(high,false);
        stoppedForCycles=any(required & string({outs.failure_category})=="periodic_convergence");
        floorFeasible=ok && high==quantizedFloor;
        if ok || high>=maximum || stoppedForCycles, break; end
        low=high; high=min(maximum,2*high);
    end
    bracketed=ok;
    if ok && ~floorFeasible
        while high-low>cfg.capacity_tolerance_kWh
            mid=(high+low)/2;
            [valid,outs,~,~,~]=trial(mid,false);
            if any(required & string({outs.failure_category})=="periodic_convergence")
                % A bounded cycle solve is not a monotone capacity failure.
                % Keep the already feasible upper bracket rather than inflate it.
                break
            end
            if valid, high=mid; else, low=mid; end
        end
    end
    high=hybrid_pack_quantize(high,quantum);
    [ok,results,xs,report,allReport]=trial(high,true);
    modeledFuel=max([results(required).max_leg_fuel_lb]);
    profile=J.missions.std_mission;
    fuel=modeledFuel*(1+profile.reserve_fuel_fraction)/ ...
        (1-profile.fuel_accounting.unusable_fuel_fraction_of_total_capacity);
    reasons=string({results.reason}); reasons=reasons(strlength(reasons)>0);
    bad=string({allReport.status})~="pass";
    reasons=[reasons,string({allReport(bad).name})+": "+string({allReport(bad).reason})];
    kind="feasible_installed_pack";
    if ~bracketed
        if stoppedForCycles
            reasons(end+1)="Periodic operating state unresolved; battery capacity search stopped";
            kind="unresolved_periodic_state";
        else
            reasons(end+1)="No feasible pack within declared capacity search bound";
            kind="failed_capacity_search_bound";
        end
    end
    allGood=all([results.feasible]) && all(string({allReport.status})=="pass");
    driver="energy_or_combined_constraints";
    if floorFeasible && ok, driver="power"; end
    if ~ok, driver="unresolved"; end
    m=struct('battery_sizing_method',"power_first_with_SOC_validation", ...
        'battery_sizing_driver',driver,'battery_power_floor',power, ...
        'fuel_lb',fuel,'modeled_fuel_burn_lb',modeledFuel, ...
        'E_battery_nominal_kWh',high,'contexts',{xs}, ...
        'mission_feasible',logical(ok),'all_cases_feasible',logical(allGood), ...
        'failure_checks_complete',logical(allGood),'closure_scope',scope, ...
        'required_case_mask',required,'required_static_mask',staticRequired, ...
        'status',"preliminary study",'hardware_verified',false, ...
        'certification_compliance_established',false,'cases',results, ...
        'constraint_report',report,'all_constraint_report',allReport,'reasons',unique(reasons), ...
        'capacity_bracketed',bracketed,'capacity_independent_failure',false, ...
        'capacity_sizing_performed',true,'capacity_result_kind',kind,'precheck',precheck, ...
        'assumptions',cfg.status);

    function [good,outs,xs,r,allR]=trial(E,traceRequested)
        outs=struct([]); allTrace=struct([]); selectedTrace=struct([]);
        for ic=1:numel(cases)
            o=hybrid_soc_simulate(cases(ic).steps,E,obj,cfg,obj.prop.hybrid.battery_soc_max,true);
            o.name=cases(ic).name; o.route_distance_nm=cases(ic).route_distance_nm;
            o.cruise_ktas=cases(ic).cruise_ktas; o.dispatch_legs=cases(ic).legs;
            o.legs=max(cases(ic).legs,o.periodic_cycles); o.reserve_case=cases(ic).reserve_case;
            if ~cases(ic).schedule_feasible
                o.feasible=false; o.reason=cases(ic).schedule_reason; o.failure_category="source_power";
            end
            if ~isempty(o.trace)
                allTrace=[allTrace,o.trace]; %#ok<AGROW>
                if required(ic), selectedTrace=[selectedTrace,o.trace]; end %#ok<AGROW>
            end
            if ~traceRequested, o.trace=struct([]); end
            if isempty(outs), outs=o; else, outs(end+1)=o; end %#ok<AGROW>
        end
        xs=trace_contexts(selectedTrace,E);
        r=evaluate_source_constraints(W_TO/obj.geom.S_ref,obj,W_TO,xs);
        if scope=="nominal"
            allR=evaluate_source_constraints(W_TO/obj.geom.S_ref,obj,W_TO,trace_contexts(allTrace,E));
        else
            allR=r;
        end
        good=all([outs(required).feasible]) && all(string({r(staticRequired).status})=="pass");
    end

    function xs=trace_contexts(trace,E)
        xs=contexts;
        for ix=1:numel(xs)
            c=demands{ix}.condition; starts=[trace.soc_start]; labels=string({trace.phase});
            if string(c.power_source)=="electric"
                if contains(c.name,'OEI')
                    mask=contains(labels,'OEI escape');
                elseif contains(c.name,'go-around') || contains(c.name,'BL')
                    mask=labels=="Electric go-around";
                elseif contains(c.name,'restart')
                    mask=contains(labels,'restart') | contains(labels,'readiness');
                elseif c.type=="takeoff" || c.type=="water_hump"
                    mask=labels=="Electric takeoff";
                else
                    mask=labels=="Electric departure climb";
                end
                if any(mask), starts=starts(mask); end
            end
            if isempty(starts), soc=obj.prop.hybrid.battery_soc_min;
            else, soc=max(obj.prop.hybrid.battery_soc_min,min(starts)); end
            xs{ix}.soc=soc; xs{ix}.E_battery_nominal_kWh=E;
        end
    end
end
