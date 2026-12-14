classdef test_SAFE_05_ifr_reserve_energy < matlab.unittest.TestCase
    methods (Test)
        function testScheduledReserveDuration(testCase)
            repoRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            configFile = fullfile(repoRoot, 'code', 'CoDR Updates', 'PSC', ...
                'Concept3_Debug_Copy', '1_Anser_Frozen_Model', ...
                'Anser_380ft2_60ft_Wing_Study', 'anser.json');
            config = jsondecode(fileread(configFile));
            segments = config.missions.std_mission.segments;
            segmentTypes = string(cellfun(@(segment) segment.type, segments, ...
                'UniformOutput', false));

            cruise = find(segmentTypes == "cruise");
            reserve = find(segmentTypes == "reserve_cruise");
            testCase.assertEqual(numel(cruise), 1);
            testCase.assertEqual(numel(reserve), 1);
            testCase.verifyGreaterThan(reserve, cruise);
            reserveMinutes = segments{reserve}.time_min;
            testCase.verifyTrue(isfinite(reserveMinutes));
            testCase.verifyGreaterThanOrEqual(reserveMinutes, 45);
        end

        function testModeledReservePerformance(testCase)
            testCase.verifyReservePerformance();
        end
    end

    methods (Access = private)
        function verifyReservePerformance(testCase)
            [study, model] = loadAnserSafetyModel(testCase);
            types = string({model.miss.segments.type});
            reserveIndex = find(types == "reserve_cruise");
            testCase.assertEqual(numel(reserveIndex), 1);

            cruise = find(types == "cruise");
            testCase.assertEqual(numel(cruise), 1);
            testCase.verifyGreaterThanOrEqual(model.miss.segments(cruise).distance_nm * 1852 / 1609.344, ...
                1000 - 1e-8);
            testCase.verifyEqual(model.miss.segments(reserveIndex).ktas, model.miss.segments(cruise).ktas);

            % Fly the whole mission up to the end of reserve so it inherits fuel and SOC.
            model.miss.segments = model.miss.segments(1:reserveIndex);
            mission = anserSizing.concept3_mission_energy(study.takeoff_weight_lb, model, ...
                CheckLimits=false, BalkedLandingConfiguration="landing_flaps_gear_up");
            reserveTrace = mission.trace(string({mission.trace.phase}) == "reserve_cruise");
            testCase.assertNotEmpty(reserveTrace);
            testCase.verifyGreaterThanOrEqual(sum([reserveTrace.duration_min]), 45 - 1e-9);
            testCase.verifyTrue(mission.feasible, strjoin(mission.reasons, "; "));
            testCase.verifyGreaterThanOrEqual(min([reserveTrace.soc_start, reserveTrace.soc_end]), ...
                model.prop.battery_min_soc - 1e-8);
            testCase.verifyTrue(study.weight_pass, "The nominal takeoff weight exceeds the sizing limit.");
            testCase.verifyTrue(study.fuel_capacity_pass, "The nominal fuel load exceeds the modeled tank capacity.");

            usableFuelLb = study.loaded_fuel_lb * (1 - model.range_analysis.unusable_fuel_fraction);
            testCase.verifyLessThanOrEqual(mission.fuel_lb, usableFuelLb + 1e-6, ...
                sprintf("Gear-up go-around leaves %.3f lb usable fuel at reserve completion.", ...
                usableFuelLb - mission.fuel_lb));
        end
    end
end
