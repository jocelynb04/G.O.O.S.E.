classdef test_SAFE_06_balked_landing < matlab.unittest.TestCase
    methods (Test)
        function testBalkedLandingAtReserveEntry(testCase)
            repoRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            configFile = fullfile(repoRoot, 'code', 'CoDR Updates', 'PSC', ...
                'Concept3_Debug_Copy', '1_Anser_Frozen_Model', ...
                'Anser_380ft2_60ft_Wing_Study', 'anser.json');
            config = jsondecode(fileread(configFile));
            segments = config.missions.std_mission.segments;
            segmentTypes = string(cellfun(@(segment) segment.type, segments, ...
                'UniformOutput', false));

            cruise = find(segmentTypes == "cruise");
            balkedLanding = find(segmentTypes == "balked_landing");
            reserve = find(segmentTypes == "reserve_cruise");
            testCase.assertEqual(numel(cruise), 1);
            testCase.assertEqual(numel(balkedLanding), 1);
            testCase.assertEqual(numel(reserve), 1);
            testCase.assertGreaterThan(balkedLanding, cruise);
            testCase.verifyEqual(segmentTypes(balkedLanding - 1), "approach");
            testCase.assertEqual(reserve, balkedLanding + 2);
            testCase.verifyEqual(segmentTypes(reserve - 1), "climb");
        end

        function testModeledBalkedLandingPerformance(testCase)
            [study, model] = loadAnserSafetyModel(testCase);
            types = string({model.miss.segments.type});
            balkedIndex = find(types == "balked_landing");
            testCase.assertEqual(numel(balkedIndex), 1);
            model.miss.segments = model.miss.segments(1:balkedIndex);
            scheduledAltitudeFt = model.miss.segments(end).alt_ft;
            entryAltitudeFt = model.miss.segments(end-1).alt_ft;
            scheduledClimbFt = scheduledAltitudeFt - entryAltitudeFt;

            for configuration = ["landing_flaps_gear_up", "landing_flaps_gear_down"]
                mission = anserSizing.concept3_mission_energy(study.takeoff_weight_lb, model, ...
                    CheckLimits=false, BalkedLandingConfiguration=configuration);
                balkedTrace = mission.trace(string({mission.trace.phase}) == "balked_landing");
                testCase.assertNotEmpty(balkedTrace);
                testCase.verifyTrue(mission.feasible, configuration + ": " + strjoin(mission.reasons, "; "));
                testCase.verifyGreaterThan(scheduledClimbFt, 0);
                modeledClimbFt = sum([balkedTrace.duration_min]) * model.mission_assumptions.balked_climb_fpm;
                testCase.verifyEqual(modeledClimbFt, scheduledClimbFt, 'AbsTol', 1e-6);
                testCase.verifyTrue(all([balkedTrace.electric_only]));
                testCase.verifyLessThanOrEqual(max([balkedTrace.battery_discharge_kw]), ...
                    model.prop.battery_discharge_bus_limit_kw() + 1e-7);
            end
        end

        function testGearDownMatchingDiagramPerformance(testCase)
            [study, model] = loadAnserSafetyModel(testCase);
            types = string({model.cons.type});
            names = string({model.cons.name});
            index = find(types == "climb_gradient" & contains(names, "balked", IgnoreCase=true));
            testCase.assertEqual(numel(index), 1);
            condition = get_con(index, model.cons);
            testCase.verifyEqual(string(condition.config), "landing_flaps_gear_down");
            testCase.verifyFalse(logical(condition.oei));
            testCase.verifyGreaterThanOrEqual(condition.G, 0.03);

            wingLoading = study.takeoff_weight_lb / model.geom.S_ref;
            limit = anserSizing.constraint_climb(wingLoading, model, index);
            testCase.verifyTrue(isfinite(limit));
            testCase.verifyLessThanOrEqual(study.takeoff_weight_lb / model.prop.P_SL, limit);
        end
    end
end
