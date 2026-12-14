classdef test_WGHT_01_passenger_and_pilot_loads < matlab.unittest.TestCase
    methods (Test)
        function testModeledPassengerAndPilotLoads(testCase)
            repoRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            configFile = fullfile(repoRoot, 'code', 'CoDR Updates', 'PSC', ...
                'Concept3_Debug_Copy', '1_Anser_Frozen_Model', ...
                'Anser_380ft2_60ft_Wing_Study', 'anser.json');
            config = jsondecode(fileread(configFile));
            payload = config.payload_definition;

            testCase.verifyEqual(payload.passengers, 9);
            testCase.verifyEqual(payload.pilots, 2);
            testCase.verifyEqual(payload.passenger_lb, 180);
            testCase.verifyEqual(payload.pilot_lb, 180);
            occupantWeightLb = payload.passengers * payload.passenger_lb + ...
                payload.pilots * payload.pilot_lb;
            testCase.verifyGreaterThanOrEqual(payload.total_lb, occupantWeightLb);
        end
    end
end
