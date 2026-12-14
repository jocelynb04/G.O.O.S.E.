function tests = test_STRUCT_01_wingspan_limit
    tests = functiontests(localfunctions);
end

function testWingspanBelowLimit(testCase)
    repoRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
    configFile = fullfile(repoRoot, 'code', 'CoDR Updates', 'PSC', ...
        'Concept3_Debug_Copy', '1_Anser_Frozen_Model', ...
        'Anser_380ft2_60ft_Wing_Study', 'anser.json');

    config = jsondecode(fileread(configFile));
    spanFt = config.geometry.openvsp_reference.wing_projected_span_ft;
    verifyLessThan(testCase, spanFt, 65);
end
