function seaplane_cost_comparison_v1()
       clear; clc;

    %% 1. Define Concepts and Comparator Aircraft
    % numbers are tenative for now, missing numbers are guessed using the
    % comparator aircraft for each concept
    
    % Comparator Aircraft: Ampaire ECO Caravan Hybrid Configuration
    concepts(1).name = 'Comparator: Ampaire ECO Caravan (Hybrid)';
    concepts(1).propulsion = 'Hybrid-Electric Turboprop';
    concepts(1).MTOW_lbs = 9062;
    concepts(1).empty_weight_lbs = 6749;
    concepts(1).energy_weight_lbs = 1400;     
    concepts(1).wingspan_ft = 52.1;           
    concepts(1).length_ft = 41.58;            
    concepts(1).energy_burn_rate = 12.5;      % GPH equivalent
    concepts(1).energy_price = 4.80;          
    concepts(1).block_speed_kts = 145;        
    concepts(1).annual_maint_hours = 120;     % Dedicated annual maintenance hours
    concepts(1).maint_hourly_rate = 130.0;    % Shop/labor rate including parts allowance
    concepts(1).corrosion_penalty = 1.15;     

    % Concept 1: Grumman G-73 Turbo Mallard Based
    concepts(2).name = '1. G-73 Based (Concentrated | Wingtip Floats | Cruciform)';
    concepts(2).propulsion = 'Jet-A Turboprop (Concentrated)';
    concepts(2).MTOW_lbs = 12490;
    concepts(2).empty_weight_lbs = 6749;      
    concepts(2).energy_weight_lbs = 2200;     
    concepts(2).wingspan_ft = 64.0;           
    concepts(2).length_ft = 41.58;            
    concepts(2).energy_burn_rate = 32.0;      
    concepts(2).energy_price = 5.50;          
    concepts(2).block_speed_kts = 155;        
    concepts(2).annual_maint_hours = 160;     % Higher due to legacy hull upkeep
    concepts(2).maint_hourly_rate = 140.0;    
    concepts(2).corrosion_penalty = 1.15;     

    % Concept 2: Cessna 208B Amphibian Based #1
    concepts(3).name = '2. C208B Based #1 (Concentrated | Pontoons | Conv. Tail)';
    concepts(3).propulsion = 'Jet-A Turboprop (Concentrated)';
    concepts(3).MTOW_lbs = 9062;              
    concepts(3).empty_weight_lbs = 6749;      
    concepts(3).energy_weight_lbs = 1650;     
    concepts(3).wingspan_ft = 52.1;           
    concepts(3).length_ft = 41.58;            
    concepts(3).energy_burn_rate = 25.0;      
    concepts(3).energy_price = 5.50;          
    concepts(3).block_speed_kts = 140;        
    concepts(3).annual_maint_hours = 130;     
    concepts(3).maint_hourly_rate = 140.0;    
    concepts(3).corrosion_penalty = 1.15;

    % Concept 3: Regent Viceroy Based (8x DEP)
    concepts(4).name = '3. Viceroy Based (8x DEP | Wingtip Floats | V-Tail)';
    concepts(4).propulsion = 'Battery Electric (8x DEP)';
    concepts(4).MTOW_lbs = 12500;             
    concepts(4).empty_weight_lbs = 7983.2;      
    concepts(4).energy_weight_lbs = 3100;     
    concepts(4).wingspan_ft = 65.0;           
    concepts(4).length_ft = 55.0;             
    concepts(4).energy_burn_rate = 420.0;     % kWh/hr equivalent power draw
    concepts(4).energy_price = 0.14;          % USD per kWh
    concepts(4).block_speed_kts = 165;        
    concepts(4).annual_maint_hours = 90;      % Lower mechanical complexity (fewer moving parts)
    concepts(4).maint_hourly_rate = 150.0;    % Specialized electric technician rate
    concepts(4).corrosion_penalty = 1.20;     

    % Concept 4: Cessna 208B Amphibian Based #2 (6x DEP)
    concepts(5).name = '4. C208B Based #2 (6x DEP | Pontoons | Cruciform)';
    concepts(5).propulsion = 'Battery Electric (6x DEP)';
    concepts(5).MTOW_lbs = 12102;             
    concepts(5).empty_weight_lbs = 6749;      
    concepts(5).energy_weight_lbs = 2950;     
    concepts(5).wingspan_ft = 52.08;          
    concepts(5).length_ft = 41.58;            
    concepts(5).energy_burn_rate = 390.0;     
    concepts(5).energy_price = 0.14;          
    concepts(5).block_speed_kts = 135;        
    concepts(5).annual_maint_hours = 95;      
    concepts(5).maint_hourly_rate = 150.0;    
    concepts(5).corrosion_penalty = 1.20;

    %% 2. Operational Routes Definition
    routes(1).name = 'NYC to DC';
    routes(1).distance_nm = 200;
    routes(1).flight_hours = 1.4;
    routes(1).trips_per_year = 300;

    routes(2).name = 'Seattle to Ketchikan';
    routes(2).distance_nm = 590;
    routes(2).flight_hours = 3.4;
    routes(2).trips_per_year = 200;

    routes(3).name = 'Philippines Island Hopping';
    routes(3).distance_nm = 972;
    routes(3).flight_hours = 5.6;
    routes(3).trips_per_year = 150;

    % Single-pilot commercial crew rate (loaded)
    single_pilot_hourly_rate = 95;     
    annual_fixed_overhead = 115000.0; % Insurance, hangar/docking, administration

    %% 3. Cost & Performance Calculation Engine Across Routes
    for r = 1:length(routes)
        rt = routes(r);
        disp(['\n=============================================================']);
        disp([' ROUTE EVALUATION: ', rt.name, ' (', num2str(rt.distance_nm), ' nmi, ', num2str(rt.flight_hours), ' hrs/trip)']);
        disp(['=============================================================']);

        route_results = table();
        annual_flight_hours = rt.flight_hours * rt.trips_per_year;

        for i = 1:length(concepts)
            c = concepts(i);

            % Flight-only hourly costs (Energy + Single Pilot)
            energy_cost_hr = c.energy_burn_rate * c.energy_price; 
            crew_cost_hr = single_pilot_hourly_rate;

            % Hourly DOC (strictly incurred during flight)
            doc_hourly_flight = energy_cost_hr + crew_cost_hr;
            trip_doc = doc_hourly_flight * rt.flight_hours;

            % Separate Annual Maintenance Cost Calculation (Fixed annual budget based on shop hours)
            annual_maintenance_cost = (c.annual_maint_hours * c.maint_hourly_rate) * c.corrosion_penalty;

            % Total Annualized Cost = (Flight DOC * Annual Flight Hours) + Annual Maintenance + Fixed Overhead
            annual_flight_doc = doc_hourly_flight * annual_flight_hours;
            annual_total_cost = annual_flight_doc + annual_maintenance_cost + annual_fixed_overhead;
            
            % Distance and Trip Metrics
            annual_distance_nm = annual_flight_hours * c.block_speed_kts;
            cost_per_nm = annual_total_cost / annual_distance_nm;
            cost_per_trip = annual_total_cost / rt.trips_per_year;

            % Store in table
            route_results.Concept{i} = c.name;
            route_results.Trip_Cost_USD(i) = round(trip_doc, 2);
            route_results.Annual_Maint_USD(i) = round(annual_maintenance_cost, 2);
            route_results.Annual_Total_USD(i) = round(annual_total_cost, 2);
            route_results.Cost_Per_NM_USD(i) = round(cost_per_nm, 2);
        end

        disp(route_results);
    end
end