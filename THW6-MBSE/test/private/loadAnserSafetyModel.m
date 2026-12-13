function [study, model] = loadAnserSafetyModel(testCase)
% Use the same frozen configuration and mass closure as the propulsion study.
repoRoot = fileparts(fileparts(fileparts(fileparts(mfilename('fullpath')))));
testCase.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(repoRoot, 'THW6-MBSE', 'src', 'sizing')));
modelFolder = fullfile(repoRoot, 'code', 'CoDR Updates', 'PSC', ...
    'Concept3_Debug_Copy', '1_Anser_Frozen_Model', ...
    'Anser_380ft2_60ft_Wing_Study');
testCase.applyFixture(matlab.unittest.fixtures.PathFixture(modelFolder));
testCase.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(modelFolder, 'framework')));
model = ttpa_disciplines(fullfile(modelFolder, 'anser.json'));
evalc('study = anserSizing.run_psc_propulsion_study();');
% CoDR takeoff-weight budget, rounded to the nearest pound.
study.budgeted_takeoff_weight_lb = 12126;
end
