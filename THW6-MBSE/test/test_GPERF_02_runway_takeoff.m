classdef test_GPERF_02_runway_takeoff < matlab.unittest.TestCase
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
    end
end
