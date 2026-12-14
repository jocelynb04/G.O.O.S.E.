function [study, model] = loadAnserSafetyModel(testCase)
% Use the same frozen configuration and mass closure as the propulsion study.
configFile = frozenAnserTestConfig(testCase);
modelFolder = fileparts(configFile);
testCase.applyFixture(matlab.unittest.fixtures.PathFixture(modelFolder));
testCase.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(modelFolder, 'framework')));
model = ttpa_disciplines(configFile);
evalc('study = anserSizing.run_psc_propulsion_study();');
% CoDR takeoff-weight budget, rounded to the nearest pound.
study.budgeted_takeoff_weight_lb = 12126;
end
