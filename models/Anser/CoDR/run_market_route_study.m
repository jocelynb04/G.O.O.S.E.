function [summary, legs] = run_market_route_study(options)
%RUN_MARKET_ROUTE_STUDY Check market-analysis trips on one fuel load.
    arguments
        options.TakeoffWeightLb (1,1) double = NaN
    end
%RUN_MARKET_ROUTE_STUDY Check the market-analysis trips on one fuel load.
    here = fileparts(mfilename('fullpath'));
    configPath = fullfile(here,'anser.json');
    obj = ttpa_disciplines(configPath);
    reserve = obj.miss;
    normal = MissionProfileReader.read_profile(configPath,'normal_mission');
    routes = [ ...
        struct('name',"New York to Washington, DC", ...
            'stops',["New York City","Washington, DC"], ...
            'distance',[230]), ...
        struct('name',"Southeast Alaska", ...
            'stops',["Seattle","Ketchikan","Sitka","Juneau","Skagway"], ...
            'distance',[666.3,184.1,93.2,87.5]), ...
        struct('name',"Philippine island loop", ...
            'stops',["Manila","Cebu City","Siargao","Boracay","Manila"], ...
            'distance',[355.6,150.8,315.3,192.2])];

    W = obj.range_analysis.evaluation_weight_lb;
    if ~isnan(options.TakeoffWeightLb)
        W = options.TakeoffWeightLb;
    end
    validateattributes(W, {'numeric'}, {'finite', 'positive'});
    payload = obj.wts.payload();
    empty = obj.wts.OEW(W);
    tank = obj.geom.wing_fuel_volume()*obj.wts.rho_fuel;
    maxFuel = min(W-empty-payload,tank);
    assert(abs(empty+payload+maxFuel-W)<0.01,'This study assumes the gross-weight limit sets the full-payload fuel budget.');
    diagramModel = obj;
    diagramModel.cons = obj.cons(string({obj.cons.type})~="water_takeoff");
    [wp,ws] = run_constraints(W/obj.geom.S_ref,diagramModel);
    assert(all((isfinite(wp)&W/obj.prop.P_SL<=wp)|(isfinite(ws(:))&W/obj.geom.S_ref<=ws(:))));
    summary = table();
    legs = table();
    for idx = 1:numel(routes)
        route = routes(idx);
        full = simulate_route(obj,normal,reserve,route,W,maxFuel);
        scenarios = "Full payload";
        cases = full;
        loads = payload;
        if full.complete && full.power_energy_pass && ~full.pass && full.required_initial_fuel_lb<=tank
            reducedPayload = floor(W-empty-full.required_initial_fuel_lb);
            if reducedPayload >= 0
                cases(2) = simulate_route(obj,normal,reserve,route,W,W-empty-reducedPayload);
                scenarios(2) = "Reduced payload";
                loads(2) = reducedPayload;
            end
        elseif full.pass
            % For the one-leg profile, find the lighter dispatch loading with
            % the same payload. The empty-weight correlation follows gross.
            [selected,err,flag] = fzero(@(gross) fuel_residual(obj,normal,reserve,route,gross,payload), ...
                [empty+payload,W]);
            assert(flag>0 && abs(err)<0.01);
            selected = ceil(selected);
            cases(2) = simulate_route(obj,normal,reserve,route,selected,selected-obj.wts.OEW(selected)-payload);
            scenarios(2) = "Full payload, mission fuel";
            loads(2) = payload;
        end
        for k = 1:numel(cases)
            a=cases(k);
            t=a.legs;
            if ~isempty(t)
                t=addvars(t,repmat(route.name,height(t),1),repmat(scenarios(k),height(t),1), ...
                    'Before',1,'NewVariableNames',{'Route','Scenario'});
                legs=[legs;t];
            end
            summary=[summary;table(route.name,scenarios(k),sum(route.distance),loads(k), ...
                a.pass,a.power_energy_pass,height(t),a.takeoff_weight_lb,a.initial_fuel_lb, ...
                a.required_initial_fuel_lb,a.total_routine_burn_lb,a.reserve_margin_lb, ...
                100*a.minimum_soc,100*a.final_soc, ...
                'VariableNames',{'Route','Scenario','Statute_mi','PayloadAndCrew_lb', ...
                'Pass','PowerEnergyPass','LegsEvaluated','InitialTakeoffWeight_lb','InitialFuel_lb', ...
                'RequiredFuel_lb','RoutineBurn_lb','WorstReserveFuelMargin_lb','MinimumSOC_pct','FinalSOC_pct'})];
        end
    end
    disp(summary);
end

function residual = fuel_residual(obj,normal,reserve,route,W,payload)
    loaded = max(0,W-obj.wts.OEW(W)-payload);
    trial = simulate_route(obj,normal,reserve,route,W,loaded);
    residual = loaded-trial.required_initial_fuel_lb;
end

function plan = simulate_route(obj,normal,reserve,route,weight,initialFuel)
    takeoffWeight = weight;
    soc = obj.prop.battery_initial_soc;
    batteryEnergy = obj.prop.battery_capacity_kwh*obj.mission_assumptions.capacity_retention;
    turnaroundSOC = obj.mission_assumptions.accessory_kw * obj.range_analysis.turnaround_min/60 ...
        / (batteryEnergy * obj.prop.eta_battery_discharge);
    usableFraction = 1-obj.range_analysis.unusable_fuel_fraction;
    unusableFuel = initialFuel*(1-usableFraction);
    lowestSOC = soc;
    lowestMargin = Inf;
    burned = 0;
    contingencyTotal = 0;
    rows = struct([]);
    for leg = 1:numel(route.distance)
        if leg > 1
            soc = soc-turnaroundSOC;
        end
        if soc < obj.prop.battery_min_soc
            lowestSOC = min(lowestSOC,soc);
            break
        end
        normalRun = run_leg(obj,normal,weight,soc,route.distance(leg));
        reserveRun = run_leg(obj,reserve,weight,soc,route.distance(leg));
        fuel = initialFuel-burned;
        reserveMargin = fuel-unusableFuel-reserveRun.fuel_lb;
        contingencyTotal = max(contingencyTotal,burned+reserveRun.fuel_lb);
        lowestMargin = min(lowestMargin,reserveMargin);
        lowestSOC = min([lowestSOC,normalRun.minimum_SOC,reserveRun.minimum_SOC]);
        fuelOnArrival = fuel-normalRun.fuel_lb;
        row = struct('Leg',leg,'From',route.stops(leg),'To',route.stops(leg+1), ...
            'Statute_mi',route.distance(leg),'DepartureWeight_lb',weight, ...
            'DepartureFuel_lb',fuel,'RoutineBurn_lb',normalRun.fuel_lb, ...
            'ArrivalFuel_lb',fuelOnArrival,'ReserveMargin_lb',reserveMargin, ...
            'DepartureSOC_pct',100*soc,'ArrivalSOC_pct',100*normalRun.final_SOC, ...
            'MinimumReserveSOC_pct',100*reserveRun.minimum_SOC, ...
            'PeakDischarge_kW',max(normalRun.peak_discharge_kw,reserveRun.peak_discharge_kw), ...
            'RoutineMinutes',normalRun.elapsed_min,'PowerEnergyPass',normalRun.feasible&&reserveRun.feasible, ...
            'FuelPass',reserveMargin>=-1e-6&&fuelOnArrival>=unusableFuel, ...
            'PowerEnergyReasons',strjoin([normalRun.reasons;reserveRun.reasons],', '));
        rows=[rows;row];
        burned = burned+normalRun.fuel_lb;
        weight = weight-normalRun.fuel_lb;
        soc = normalRun.final_SOC;
    end
    assert(abs(takeoffWeight-weight-burned)<1e-6);
    complete = numel(rows)==numel(route.distance);
    required = NaN;
    if complete
        required = max(burned,contingencyTotal)/usableFraction;
    end
    powerPass = complete && all([rows.PowerEnergyPass]);
    plan = struct('pass',powerPass && initialFuel>=required-1e-6, ...
        'complete',complete,'power_energy_pass',powerPass, ...
        'takeoff_weight_lb',takeoffWeight,'initial_fuel_lb',initialFuel, ...
        'required_initial_fuel_lb',required,'total_routine_burn_lb',burned, ...
        'minimum_soc',lowestSOC,'reserve_margin_lb',lowestMargin,'final_soc',soc, ...
        'legs',struct2table(rows));
end

function result = run_leg(obj,profile,weight,soc,distanceMi)
    index = find(string({profile.segments.type})=="cruise");
    profile.segments(index).distance_nm = distanceMi/1.150779448;
    obj.miss = profile;
    result = concept3_mission_energy(weight,obj,CheckLimits=false,InitialSOC=soc);
end

