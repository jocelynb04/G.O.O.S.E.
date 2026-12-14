classdef test_WDC_01_wingtip_float_geometry < matlab.unittest.TestCase
    methods (Test)
        function testModeledWingtipFloatGeometry(testCase)
            [~, model] = loadAnserSafetyModel(testCase);
            geometry = model.geom;
            dimensionsFt = [geometry.w_wingtip_float, geometry.h_wingtip_float, ...
                geometry.l_wingtip_float];
            testCase.verifyTrue(all(isfinite(dimensionsFt) & dimensionsFt > 0));
            testCase.verifyGreaterThan(geometry.S_wet_wingtip_float, 0);
            testCase.verifyGreaterThan(geometry.S_wet_float_struts, 0);

            % Use the modeled offset and width to check the float envelope.
            inboardFt = geometry.offset_wingtip_float - geometry.w_wingtip_float / 2;
            outboardFt = geometry.offset_wingtip_float + geometry.w_wingtip_float / 2;
            testCase.verifyGreaterThan(inboardFt, geometry.w_fus / 2);
            testCase.verifyLessThanOrEqual(outboardFt, geometry.b / 2);
        end
    end
end
