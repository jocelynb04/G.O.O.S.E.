classdef test_PERF_02 < matlab.unittest.TestCase
    methods (Test)
        function testBatteryAssistedCruisePower(testCase)
            testCase.verifyCruisePower(true);
        end

        function testGeneratorOnlyCruisePower(testCase)
            testCase.verifyCruisePower(false);
        end
    end

    methods (Test)
        function testModeledBatteryAssistedCruiseEndurance(testCase)
            [study,model] = loadAnserSafetyModel(testCase);
            weightLb = study.budgeted_takeoff_weight_lb;
            mission = concept3_mission_energy(weightLb,model,CheckLimits=false);
            firstCruise = find(string({mission.trace.phase}) == "cruise",1);
            testCase.assertNotEmpty(firstCruise);
            usableFuelLb = study.loaded_fuel_lb * (1-model.range_analysis.unusable_fuel_fraction) ...
                - sum([mission.trace(1:firstCruise-1).fuel_lb]);
            initialSOC = mission.trace(firstCruise).soc_start;
            result = psc_cruise_endurance(model,weightLb,10000,180,initialSOC,usableFuelLb);
            testCase.verifyTrue(result.power_and_lift_pass);
            testCase.verifyGreaterThan(result.steady_cruise_limit_min,0);
            testCase.verifyTrue(isfinite(result.steady_cruise_limit_min));
        end
    end

    methods (Access = private)
        function verifyCruisePower(testCase, batteryBoost)
            [study, model] = loadAnserSafetyModel(testCase);
            index = find(string({model.cons.type}) == "cruise_speed");
            testCase.assertEqual(numel(index), 1);
            condition = get_con(index, model.cons);
            testCase.verifyEqual(condition.alt, 10000);
            testCase.verifyEqual(condition.ktas, 180);
            testCase.verifyEqual(condition.beta, 1, 'AbsTol', 1e-9);

            % Use the budgeted Anser takeoff weight for both power cases.
            weightLb = study.budgeted_takeoff_weight_lb;
            model.cons(index).battery_boost = batteryBoost;
            [limit, detail] = constraint_cruise_speed(weightLb / model.geom.S_ref, model, index);
            testCase.assertTrue(isfinite(limit) && limit > 0);
            availableHp = detail.kP * model.prop.P_SL;
            powerLoading = weightLb / model.prop.P_SL;
            requiredHp = availableHp * powerLoading / limit;
            testCase.verifyLessThanOrEqual(requiredHp, availableHp, ...
                sprintf("At %.0f lb: %.1f hp required, %.1f hp available (battery boost %d).", ...
                weightLb, requiredHp, availableHp, batteryBoost));
        end
    end

    methods (Test)
        function testReaches180KTASDuringCruise(testCase)
            [study,model] = loadAnserSafetyModel(testCase);
            weightLb = study.budgeted_takeoff_weight_lb;
            index = find(string({model.cons.type}) == "cruise_speed");
            testCase.assertEqual(numel(index),1);
            condition = get_con(index,model.cons);
            testCase.verifyEqual(condition.alt,10000);
            testCase.verifyEqual(condition.ktas,180);
            testCase.verifyEqual(condition.beta,1,'AbsTol',1e-9);

            cruise = model.miss.segments(string({model.miss.segments.type}) == "cruise");
            testCase.assertEqual(numel(cruise),1);
            testCase.verifyEqual(cruise.alt_ft,condition.alt);
            mission = concept3_mission_energy(weightLb,model,CheckLimits=false);
            firstCruise = find(string({mission.trace.phase}) == "cruise",1);
            testCase.assertNotEmpty(firstCruise);
            usableFuel = study.loaded_fuel_lb*(1-model.range_analysis.unusable_fuel_fraction) ...
                - sum([mission.trace(1:firstCruise-1).fuel_lb]);
            result = psc_cruise_acceleration(weightLb,model,index,cruise.ktas, ...
                mission.trace(firstCruise).soc_start,cruise.distance_nm,usableFuel);
            testCase.verifyTrue(result.reaches_target, sprintf( ...
                "At %.0f lb: %.1f s, %.2f nmi, %.2f kWh, end SOC %.1f%%.", ...
                weightLb,result.acceleration_sec,result.distance_nm,result.battery_draw_kwh,100*result.end_soc));
        end
    end
end
