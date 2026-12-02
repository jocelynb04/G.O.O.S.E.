classdef Concept4ReferenceTest < matlab.unittest.TestCase
    methods (Test)
        function fixedGeometryAndPayload(testCase)
            [J,p,g] = Concept4ReferenceTest.models();
            w = SeaplaneWeights(J,g,p);
            testCase.verifyEqual(g.S_ref,279);
            testCase.verifyEqual(g.b,52.083333);
            testCase.verifyEqual(g.AR,g.b^2/279,'AbsTol',1e-12);
            testCase.verifyEqual(g.l_fus,41.5,'AbsTol',1e-12);
            testCase.verifyEqual(p.n_motors,6);
            testCase.verifyEqual(w.payload(),2430);
            testCase.verifyError(@() run_concept4_lightweight_fixedwing(325,[]),'C4:FixedWing');
        end

        function sharedTurbineAndElectricalCap(testCase)
            [J,p] = Concept4ReferenceTest.models();
            testCase.verifyEqual(p.n_engines,1);
            testCase.verifyEqual(p.n_generators,2);
            [bus,terminal,shaft] = p.generator_available_bus_kw(0);
            testCase.verifyEqual(shaft,906,'AbsTol',1e-10);
            testCase.verifyEqual(terminal,600);
            testCase.verifyEqual(bus,588,'AbsTol',1e-10);
            testCase.verifyEqual(p.generator_available_bus_kw(10000),588,'AbsTol',1e-10);
            testCase.verifyEqual(p.generator_available_bus_kw(10000,1),294,'AbsTol',1e-10);
            testCase.verifyEqual(p.generator_available_bus_kw(10000,0,1),0);
            testCase.verifyLessThan(p.generator_available_bus_kw(30000),588);
            p.battery_installed_mass_kg = 400;
            b = p.installed_mass_breakdown();
            testCase.verifyEqual(b.battery_lb,400*2.20462262185,'AbsTol',1e-10);
            testCase.verifyEqual(b.generators_lb,600/J.propulsion.generator_specific_power_kw_per_kg ...
                *2.20462262185,'AbsTol',1e-10);
            testCase.verifyEqual(b.turboshafts_lb,906/J.propulsion.turboshaft_specific_power_kw_per_kg ...
                *2.20462262185,'AbsTol',1e-10);
        end

        function tailGeometryFeedsDragAndWeight(testCase)
            [J,p,g] = Concept4ReferenceTest.models();
            a = SeaplaneAero_Concept4(J,g);
            w = SeaplaneWeights(J,g,p);
            d = a.drag_breakdown();
            bd = w.OEW_breakdown(12500);
            layout = g.tail_layout;
            testCase.verifyEqual([g.S_ht,g.S_vt],[84,60.2]);
            testCase.verifyEqual(g.b_ht,21+2/12,'AbsTol',1e-9);
            testCase.verifyEqual(layout.mount_height_ft,4.47,'AbsTol',1e-12);
            testCase.verifyTrue(layout.station_envelope_screen_pass);
            testCase.verifyEqual(layout.horizontal_volume_coefficient, ...
                84*layout.horizontal_arm_ft/(279*g.MAC),'AbsTol',1e-12);
            testCase.verifyGreaterThan(d.components.horizontal_tail.CD0,0);
            testCase.verifyGreaterThan(d.components.vertical_tail.CD0,0);
            testCase.verifyEqual(bd.horizontal_tail,168);
        end

        function motorPeakAndCommonTurbineOut(testCase)
            [~,p] = Concept4ReferenceTest.models();
            p.battery_installed_mass_kg = 700;
            demand = p.P_SL*0.9;
            testCase.verifyError(@() p.power_balance(demand,0.01,0,'takeoff',[],[],0,0, ...
                'continuous'),'C4:PowerUnavailable');
            peak = p.power_balance(demand,0.01,0,'takeoff',[],[],0,0,'takeoff');
            testCase.verifyEqual(peak.motor_shaft_kw,demand*0.7456998715822702,'AbsTol',1e-9);
            dropout = p.power_balance(500,0.01,10000,'cruise',[],[],0,0,'continuous',false,1);
            testCase.verifyEqual(dropout.generator_bus_kw,0);
            testCase.verifyEqual(dropout.battery_bus_kw,dropout.motor_bus_kw);
            testCase.verifyLessThan(dropout.soc_end,p.battery_initial_soc);
        end

        function referenceFloatsFailTarget(testCase)
            [J,p,g] = Concept4ReferenceTest.models();
            h = SeaplaneHydro_Concept4(J,g);
            w = SeaplaneWeights(J,g,p);
            b = h.buoyancy_screen(12500);
            bd = w.OEW_breakdown(12500);
            testCase.verifyEqual(b.full_float_displacement_lb,16480,'AbsTol',1e-8);
            testCase.verifyEqual(b.float_displacement_shortfall_lb,6020,'AbsTol',1e-8);
            testCase.verifyEqual(b.rfp_below_cabin_floor_screen,'FAIL_REFERENCE_FLOAT_DISPLACEMENT');
            testCase.verifyEqual(bd.float_system,1678);
            testCase.verifyFalse(isfield(bd,'landing_gear'));
        end

        function coupledRunUsesInstalledLimits(testCase)
            r = run_concept4_lightweight_fixedwing([],[]);
            testCase.verifyTrue(r.converged);
            testCase.verifyEqual(r.bsfc_lb_per_shp_hr,0.45);
            testCase.verifyEqual(r.turbine_continuous_shaft_kw,906);
            testCase.verifyEqual(r.turbine_takeoff_shaft_kw,954);
            testCase.verifyEqual(r.status,'WEIGHT_CLOSED_REFERENCE_FLOATS_INFEASIBLE');
            rows = r.mission.segments;
            electric = [rows.electric_only];
            testCase.verifyEqual([rows(electric).turbine_shaft_kw],zeros(1,sum(electric)));
            testCase.verifyLessThanOrEqual(max([rows.generator_terminal_kw]),600);
            testCase.verifyLessThanOrEqual(max([rows.generator_bus_kw]),588);
            testCase.verifyLessThanOrEqual(max([rows.battery_bus_kw]),r.installed_battery_bus_limit_kw);
            testCase.verifyGreaterThanOrEqual(min([rows.soc_end]),0.15);
            testCase.verifyEqual([rows.soc_end]-[rows.soc_start], ...
                -[rows.pack_energy_change_kwh]/r.installed_battery_capacity_kwh,'AbsTol',1e-10);
        end
    end
    methods (Static,Access=private)
        function [J,p,g] = models()
            here = fileparts(mfilename('fullpath'));
            J = jsondecode(fileread(fullfile(here,'Concept4_reference_aircraft.json')));
            p = SeaplaneProp_Concept4(J);
            g = SeaplaneGeom(J,p);
        end
    end
end
