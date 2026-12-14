classdef test_PROP_01_operation_without_shore_charging < matlab.unittest.TestCase
    properties (Constant, Access = private)
        MultiLegRoutes = ["Southeast Alaska", "Philippine island loop"]
    end

    methods (Test)
        function testModeledMultiLegOperationWithoutShoreCharging(testCase)
            [summary, legs] = testCase.runRouteStudy();
            for route = testCase.MultiLegRoutes
                feasible = summary(summary.Route == route & summary.Pass & summary.LegsEvaluated > 1, :);
                testCase.assertNotEmpty(feasible, "No feasible multi-leg scenario for " + route);
                % A passing full-payload case comes first when the analysis produces one.
                trip = legs(legs.Route == route & legs.Scenario == feasible.Scenario(1), :);
                testCase.assertGreaterThan(height(trip), 1);
                testCase.verifyEqual(sum(trip.Statute_mi), feasible.Statute_mi(1), 'AbsTol', 1e-6);
                testCase.verifyTrue(all(trip.PowerEnergyPass & trip.FuelPass));
                testCase.verifyLessThanOrEqual(trip.DepartureSOC_pct(2:end), ...
                    trip.ArrivalSOC_pct(1:end-1) + 1e-8);
            end
        end

        function testFullPayloadRouteFuelSensitivity(testCase)
            [summary, ~] = testCase.runRouteStudy();
            for route = testCase.MultiLegRoutes
                trip = summary(summary.Route == route & summary.Scenario == "Full payload", :);
                testCase.assertEqual(height(trip), 1);
                testCase.verifyGreaterThanOrEqual(trip.PayloadAndCrew_lb, 2430);
                testCase.verifyTrue(trip.Pass, sprintf("%s: %.1f lb worst reserve fuel margin.", ...
                    route, trip.WorstReserveFuelMargin_lb));
            end
        end
    end

    methods (Access = private)
        function [summary, legs] = runRouteStudy(testCase)
            study = loadAnserSafetyModel(testCase);
            evalc('[summary, legs] = run_market_route_study(TakeoffWeightLb=study.budgeted_takeoff_weight_lb);');
        end
    end
end
