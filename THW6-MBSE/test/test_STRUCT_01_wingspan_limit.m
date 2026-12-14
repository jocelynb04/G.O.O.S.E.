function tests = test_STRUCT_01_wingspan_limit
    tests = functiontests(localfunctions);
end

function testWingspanBelowLimit(testCase)
    configFile = frozenAnserTestConfig(testCase);

    config = jsondecode(fileread(configFile));
    spanFt = config.geometry.openvsp_reference.wing_projected_span_ft;
    verifyLessThan(testCase, spanFt, 65);
end
