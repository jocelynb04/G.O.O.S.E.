function verify_openvsp_geometry()
%VERIFY_OPENVSP_GEOMETRY Check the baseline reference and the scaled wing candidate.
    obj = ttpa_disciplines();
    g = obj.geom;
    r = g.openvsp_reference;
    assert(strcmp(r.source_file, 'PSCUpdate.vsp3'));
    assert(abs(g.S_ref - 380) < 1e-8);
    assert(abs(g.b - 60) < 1e-8);
    assert(abs(r.wing_area_ft2 - 420) < 1e-8);
    chordScale = (380 / 420) * (63.7564606778717 / 60);
    assert(abs(g.MAC - 6.963188847357309 * chordScale) < 1e-8);
    assert(abs(g.c_root - 9.375 * chordScale) < 1e-8 && abs(g.c_tip - 3.75 * chordScale) < 1e-8);
    assert(abs(g.horizontal_tail.area_ft2 - 83.7) < 1e-8);
    assert(abs(g.vertical_tail.area_ft2 - 66.02537045074089) < 1e-8);
    assert(abs(g.horizontal_tail.span_ft - 18) < 1e-8);
    assert(abs(g.vertical_tail.span_ft - 11.50236220472441) < 1e-8);
    assert(abs(g.l_fus - 55) < 1e-8);
    expected_wet = r.wing_wet_ft2 * 380 / 420 + r.horizontal_tail_wet_ft2 + r.vertical_tail_wet_ft2 ...
        + r.fuselage_wet_ft2 + r.nacelle_wet_ft2 + 2*r.float_wet_each_ft2 + r.float_strut_wet_ft2;
    assert(abs(g.S_wet - expected_wet) < 1e-8);
    baseline_wet = expected_wet + r.wing_wet_ft2 * (1 - 380 / 420);
    assert(abs(baseline_wet + r.gear_wet_ft2 + r.propeller_wet_total_ft2 - r.compgeom_total_wet_ft2) < 3e-5);
    assert(abs(obj.aero.CD0 - obj.aero.Cfe*expected_wet/g.S_ref) < 1e-10);
    assert(obj.prop.n_motors == size(r.propeller_positions_ft, 1));

    a = matchingdiagram();
    assert(all(isfinite(a.WP_envelope)));
    design = a.concept3_design_point;
    assert(abs(design.wing_loading_psf - obj.sizing.W_TO_guess_lbf/g.S_ref) < 1e-8);
    assert(isfinite(design.required_power_hp) && design.required_power_hp > 0);
    bd = obj.wts.OEW_breakdown(obj.sizing.W_TO_guess_lbf);
    assert(abs(bd.horizontal_tail - obj.wts.rho_horizontal_tail*g.horizontal_tail.area_ft2) < 1e-8);
    assert(abs(bd.vertical_tail - obj.wts.rho_vertical_tail*g.vertical_tail.area_ft2) < 1e-8);
    assert(abs(bd.float_struts - obj.wts.rho_wing*g.S_float_struts) < 1e-8);
    assert(isfinite(bd.total) && bd.total > 0);

    % The sizing pass must evaluate the fixed wing even if the caller supplies a different area.
    try
        sizing_pass(obj, max(a.WS_wall + 1, design.wing_loading_psf)*g.S_ref, ...
            obj.prop.P_SL, 1.1*g.S_ref, a.WS_sweep);
        error('PSC:ExpectedLandingLimit', 'Expected the fixed-wing loading limit to reject this weight.');
    catch ME
        assert(strcmp(ME.identifier, 'sizing_pass:FixedWingLoading'), '%s', ME.message);
    end
    assert(abs(g.S_ref - 380) < 1e-8);
    fprintf('PSC geometry checks passed. Projected span %.3f ft, total tail %.3f ft^2, CD0 %.5f.\n', ...
        g.b, g.horizontal_tail.area_ft2 + g.vertical_tail.area_ft2, obj.aero.CD0);
end
