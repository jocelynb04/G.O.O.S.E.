classdef test_PERF_04_critical_thrust_loss_climb < matlab.unittest.TestCase
    methods (Test)
        function testSustainedClimbWithOneGeneratorOut(testCase)
            [study,model] = loadAnserSafetyModel(testCase);
            result = psc_best_climb_rate(model,study.budgeted_takeoff_weight_lb,0, ...
                FailedGenerators=1);
            testCase.verifyGreaterThanOrEqual(result.best_rate_fpm,450, ...
                sprintf("One generator out: %.1f ft/min at %.1f KTAS.", ...
                result.best_rate_fpm,result.best_rate_ktas));
        end

        function testClimbPowerWithOneMotorOut(testCase)
            [study,model] = loadAnserSafetyModel(testCase);
            result = psc_best_climb_rate(model,study.budgeted_takeoff_weight_lb,0, ...
                FailedMotors=1);
            testCase.verifyGreaterThanOrEqual(result.best_rate_fpm,450, ...
                sprintf("One motor out, zero added propeller drag: %.1f ft/min at %.1f KTAS.", ...
                result.best_rate_fpm,result.best_rate_ktas));
        end
    end
end
