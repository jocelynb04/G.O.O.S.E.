classdef test_PERF_03_climb_at_10000_ft < matlab.unittest.TestCase
    methods (Test)
        function testBestClimbAt10000Ft(testCase)
            [study,model] = loadAnserSafetyModel(testCase);
            result = psc_best_climb_rate(model,study.budgeted_takeoff_weight_lb,10000);
            testCase.verifyGreaterThanOrEqual(result.best_rate_fpm,500, ...
                sprintf("Generator-only best rate %.1f ft/min at %.1f KTAS.", ...
                result.best_rate_fpm,result.best_rate_ktas));
        end
    end
end
