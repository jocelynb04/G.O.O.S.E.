classdef test_FUNC_01 < matlab.unittest.TestCase
    methods (Test)
        function testModeledRunwayTakeoffScreen(testCase)
            [study, model] = loadAnserSafetyModel(testCase);
            weightLb = study.budgeted_takeoff_weight_lb;
            index = find(string({model.cons.type}) == "takeoff");
            testCase.assertEqual(numel(index), 1);
            condition = get_con(index, model.cons);
            testCase.verifyEqual(string(condition.config), "takeoff_flaps_gear_down");
            limit = anserSizing.constraint_takeoff(weightLb / model.geom.S_ref, model, index);
            testCase.verifyLessThanOrEqual(weightLb / model.prop.P_SL, limit, ...
                sprintf("Runway ground-roll power loading at %.0f lb exceeds the modeled limit.", weightLb));
        end

        function testPreliminaryCalmWaterLiftoffScreen(testCase)
            [study, model] = loadAnserSafetyModel(testCase);
            weightLb = study.budgeted_takeoff_weight_lb;
            model.wts.W_TO = weightLb;
            index = find(string({model.cons.type}) == "water_takeoff");
            testCase.assertEqual(numel(index), 1);
            condition = get_con(index, model.cons);
            testCase.verifyEqual(string(condition.config), "takeoff_flaps_gear_up");
            [~, water] = anserSizing.constraint_water_takeoff(weightLb / model.geom.S_ref, model, index);
            testCase.verifyLessThanOrEqual(water.distance_ft, condition.distance_ft, ...
                sprintf("Preliminary water run at %.0f lb: %.1f hp required, %.1f hp available.", ...
                weightLb, water.required_shaft_hp, water.available_shaft_hp));
        end
    end
end
