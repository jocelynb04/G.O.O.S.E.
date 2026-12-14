classdef test_PROP_04_surface_operation_fuel_burn < matlab.unittest.TestCase
    methods (Test)
        % This is a mission energy check for the modeled phases.
        function testNoFuelBurnDuringModeledSurfacePhases(testCase)
            [study, model] = loadAnserSafetyModel(testCase);
            mission = anserSizing.concept3_mission_energy( ...
                study.budgeted_takeoff_weight_lb, model, CheckLimits=false);
            trace = mission.trace;
            requiredPhases = ["takeoff", "landing", "taxi"];
            phase = [trace.phase];
            testCase.assertTrue(all(ismember(requiredPhases, phase)));

            surfaceSteps = trace(ismember(phase, requiredPhases));
            testCase.verifyEqual([surfaceSteps.generator_bus_kw], zeros(size(surfaceSteps)));
            testCase.verifyEqual([surfaceSteps.fuel_lb], zeros(size(surfaceSteps)));
            testCase.verifyTrue(all([surfaceSteps.duration_min] > 0));
        end
    end
end
