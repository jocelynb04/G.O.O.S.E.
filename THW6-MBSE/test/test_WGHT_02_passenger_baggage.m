classdef test_WGHT_02_passenger_baggage < matlab.unittest.TestCase
    methods (Test)
        function testModeledPassengerBaggageAllowance(testCase)
            configFile = frozenAnserTestConfig(testCase);
            config = jsondecode(fileread(configFile));
            payload = config.payload_definition;

            % The RFP assigns baggage to passengers.
            modeledOccupantWeightLb = payload.passengers * payload.passenger_lb + ...
                payload.pilots * payload.pilot_lb;
            modeledBaggageWeightLb = payload.passengers * ...
                payload.baggage_lb_per_passenger;
            testCase.verifyGreaterThanOrEqual(payload.passengers, 9);
            testCase.verifyGreaterThanOrEqual(payload.baggage_lb_per_passenger, 50);
            testCase.verifyGreaterThanOrEqual(payload.total_lb, ...
                modeledOccupantWeightLb + modeledBaggageWeightLb);
        end
    end
end
