classdef test_WGHT_03 < matlab.unittest.TestCase
    methods (Test)
        function testModeledCommuterDesignBounds(testCase)
            [study, model] = loadAnserSafetyModel(testCase);
            configFile = fullfile(fileparts(which('ttpa_disciplines')), 'anser.json');
            config = jsondecode(fileread(configFile));

            testCase.verifyLessThanOrEqual(config.payload_definition.passengers, 9);
            testCase.verifyTrue(startsWith(model.prop.engine_scaling_class, "turboshaft"));
            % Zero fuel provides an upper bound within this aircraft's weight budget.
            zeroFuelPayloadBoundLb = study.budgeted_takeoff_weight_lb - ...
                model.wts.OEW(study.budgeted_takeoff_weight_lb);
            testCase.verifyGreaterThanOrEqual(zeroFuelPayloadBoundLb, model.wts.payload());
            testCase.verifyLessThanOrEqual(zeroFuelPayloadBoundLb, 7500);
        end
    end
end
