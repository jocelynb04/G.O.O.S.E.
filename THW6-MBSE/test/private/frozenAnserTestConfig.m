function configFile = frozenAnserTestConfig(testCase)
% Resolve the shared frozen model even when this test runs outside the project.
mbseFolder = fileparts(fileparts(fileparts(mfilename('fullpath'))));
sizingFolder = fullfile(mbseFolder, 'src', 'sizing');
testCase.applyFixture(matlab.unittest.fixtures.PathFixture(sizingFolder));
configFile = anserSizing.frozenConfig();
end
