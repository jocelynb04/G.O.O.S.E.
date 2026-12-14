classdef test_PERF_05_turnaround_time < matlab.unittest.TestCase
    methods (Test)
        function testModeledTurnaroundTimeAndEnergy(testCase)
            [study, model] = loadAnserSafetyModel(testCase);
            minutes = model.range_analysis.turnaround_min;
            testCase.verifyGreaterThan(minutes, 0);
            testCase.verifyLessThanOrEqual(minutes, 30);

            evalc('[~, legs] = run_market_route_study(TakeoffWeightLb=study.budgeted_takeoff_weight_lb);');
            trip = legs(legs.Route == "Southeast Alaska" & legs.Scenario == "Full payload", :);
            testCase.assertGreaterThan(height(trip), 1);
            testCase.verifyEqual(trip.DepartureWeight_lb(1), study.budgeted_takeoff_weight_lb, ...
                'AbsTol', 1e-6);
            % The route analysis applies the stop's accessory load to stored battery energy.
            retainedCapacityKWh = model.prop.battery_capacity_kwh * model.mission_assumptions.capacity_retention;
            stopEnergyKWh = model.mission_assumptions.accessory_kw * minutes / 60 / model.prop.eta_battery_discharge;
            expectedDropPct = 100 * stopEnergyKWh / retainedCapacityKWh;
            modeledDropPct = trip.ArrivalSOC_pct(1:end-1) - trip.DepartureSOC_pct(2:end);
            testCase.verifyEqual(modeledDropPct, repmat(expectedDropPct, height(trip)-1, 1), ...
                'AbsTol', 1e-6);
        end
    end
end
