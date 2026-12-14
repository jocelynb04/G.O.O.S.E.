classdef test_WGHT_03_commuter_design_bounds < matlab.unittest.TestCase
    methods (Test)
        function testModeledCommuterDesignBounds(testCase)
            [study, model] = loadAnserSafetyModel(testCase);
            config = jsondecode(fileread(anserSizing.frozenConfig()));

            % CoDR slide 4 defines the nine-passenger design configuration.
            % Flightcrew are tracked separately in the frozen input.
            codrPassengerSeats = 9;
            testCase.verifyEqual(config.payload_definition.passengers, codrPassengerSeats);
            testCase.verifyTrue(startsWith(model.prop.engine_scaling_class, "turboshaft"));

            weightLb = study.budgeted_takeoff_weight_lb;
            empty = model.wts.OEW_breakdown(weightLb);
            % Keep only identified fixed components. Omitting the generic
            % empty-weight allowance, installation allowance, and operating
            % load increases the upper bound on payload at the design MTOW.
            fixedComponentsLb = [empty.wing, empty.horizontal_tail, empty.vertical_tail, ...
                empty.fuselage, empty.wingtip_floats, empty.float_struts, empty.landing_gear, ...
                empty.battery, empty.motors, empty.motor_inverters, ...
                empty.turboshafts, empty.generators, empty.propellers];
            % The selected integrated motor drive has no separate inverter mass.
            testCase.assertTrue(all(isfinite(fixedComponentsLb) & fixedComponentsLb >= 0));
            fixedWeightLb = sum(fixedComponentsLb);
            payloadUpperBoundLb = weightLb - fixedWeightLb;

            testCase.verifyGreaterThanOrEqual(payloadUpperBoundLb, model.wts.payload());
            testCase.verifyLessThanOrEqual(payloadUpperBoundLb, 7500, sprintf( ...
                "A %.0f lb takeoff budget minus %.1f lb of fixed modeled components leaves a %.1f lb payload upper bound.", ...
                weightLb, fixedWeightLb, payloadUpperBoundLb));
            fprintf("WGHT_03 CoDR: %d passenger seats, %.2f lb identified fixed weight, %.2f lb payload upper bound.\n", ...
                codrPassengerSeats, fixedWeightLb, payloadUpperBoundLb);
        end
    end
end
