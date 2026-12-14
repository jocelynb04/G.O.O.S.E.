classdef test_PERF_10_sea_level_climb < matlab.unittest.TestCase
    methods (Test)
        function testSeaLevelClimbAtMaximumModeledPower(testCase)
            [study,model] = loadAnserSafetyModel(testCase);
            result = psc_best_climb_rate(model,study.budgeted_takeoff_weight_lb,0, ...
                BatteryBusKW=model.prop.battery_discharge_bus_limit_kw());
            testCase.verifyGreaterThanOrEqual(result.best_rate_fpm,2000, ...
                sprintf("Battery-assisted best rate %.1f ft/min at %.1f KTAS.", ...
                result.best_rate_fpm,result.best_rate_ktas));
        end
    end
end
