classdef test_PERF_01_full_payload_range < matlab.unittest.TestCase
    methods (Test)
        function testModeledFullPayloadRange(testCase)
            [study, model] = loadAnserSafetyModel(testCase);
            mission = anserSizing.concept3_mission_energy(study.takeoff_weight_lb, model, CheckLimits=false);
            types = string({model.miss.segments.type});
            cruise = model.miss.segments(types == "cruise");
            testCase.assertEqual(numel(cruise), 1);
            cruiseTrace = mission.trace(string({mission.trace.phase}) == "cruise");
            testCase.assertNotEmpty(cruiseTrace);
            % The nominal simulation has zero headwind. KTAS is nautical miles per hour.
            cruiseMinutes = sum([cruiseTrace.duration_min]);
            distanceMi = cruise.ktas * cruiseMinutes / 60 * 1.150779448;

            testCase.verifyGreaterThanOrEqual(distanceMi, 1000 - 1e-6);
            testCase.verifyGreaterThanOrEqual(study.payload_lb, 2430);
            testCase.verifyLessThanOrEqual(study.takeoff_weight_lb, study.budgeted_takeoff_weight_lb);
            testCase.verifyLessThan(study.takeoff_weight_lb, ...
                model.range_analysis.maximum_certificated_weight_exclusive_lb);
            testCase.verifyLessThanOrEqual(study.loaded_fuel_lb, study.fuel_capacity_screen_lb);
            usableFuelLb = study.loaded_fuel_lb * (1 - model.range_analysis.unusable_fuel_fraction);
            testCase.verifyLessThanOrEqual(mission.fuel_lb, usableFuelLb + 1e-6);
            testCase.verifyTrue(mission.feasible, strjoin(mission.reasons, "; "));
            testCase.verifyGreaterThanOrEqual(mission.minimum_SOC, model.prop.battery_min_soc);
        end
    end
end
