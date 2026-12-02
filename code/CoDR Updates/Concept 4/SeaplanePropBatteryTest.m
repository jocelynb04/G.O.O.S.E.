classdef SeaplanePropBatteryTest < matlab.unittest.TestCase
    %SeaplanePropBatteryTest - Check installed-pack power enforcement.
    %   Artificial masses and limits below are software boundary fixtures,
    %   not new engineering inputs or hardware performance claims.
    methods (Test)
        function candidateLimitMatchesInstalledMass(testCase)
            [p,s] = SeaplanePropBatteryTest.fixture();
            testCase.verifyEqual(p.battery_discharge_limit_bus_kw(), ...
                s.installed_battery_bus_limit_kw,'AbsTol',1e-9);
            testCase.verifyLessThan(p.battery_discharge_limit_bus_kw(), ...
                p.battery_max_discharge_bus_kw);
        end
        function rejectAboveInstalledPackBelowConfiguredCeiling(testCase)
            p = SeaplanePropBatteryTest.fixture();
            shaft = 850*p.eta_motor*p.eta_inverter/0.7456998715822702;
            testCase.verifyError(@() p.power_balance(shaft,0.01,0,'takeoff'), ...
                'C4:PowerUnavailable');
        end
        function nominalTakeoffStillAllowed(testCase)
            p = SeaplanePropBatteryTest.fixture();
            r = p.power_balance(900,2/60,0,'takeoff');
            testCase.verifyEqual(r.battery_bus_kw, ...
                p.motor_bus_kw(900),'AbsTol',1e-9);
            testCase.verifyEqual(r.generator_bus_kw,0,'AbsTol',1e-12);
        end
        function capabilityChangesWithMass(testCase)
            p = SeaplanePropBatteryTest.fixture();
            p.battery_installed_mass_kg = 100;
            first = p.battery_discharge_limit_bus_kw();
            p.battery_installed_mass_kg = 200;
            second = p.battery_discharge_limit_bus_kw();
            testCase.verifyEqual(second,2*first,'AbsTol',1e-12);
        end
        function configuredCeilingStillApplies(testCase)
            p = SeaplanePropBatteryTest.fixture();
            p.battery_installed_mass_kg = 1000;
            p.battery_max_discharge_bus_kw = 100;
            shaft = 110*p.eta_motor*p.eta_inverter/0.7456998715822702;
            testCase.verifyEqual(p.battery_discharge_limit_bus_kw(),100,'AbsTol',1e-12);
            testCase.verifyError(@() p.power_balance(shaft,0.01,0,'takeoff'), ...
                'C4:PowerUnavailable');
        end
        function defaultUsesModeledMass(testCase)
            p = SeaplanePropBatteryTest.fixture();
            p.battery_installed_mass_kg = [];
            p.P_SL = 100;
            p.battery_capacity_kwh = 10;
            b = p.battery_mass_breakdown();
            expected = min(p.battery_max_discharge_bus_kw, ...
                b.battery_mass_kg*p.J.propulsion.battery_specific_power_kw_per_kg ...
                *p.eta_battery_discharge);
            testCase.verifyEqual(p.battery_discharge_limit_bus_kw(),expected, ...
                'AbsTol',1e-12);
            testCase.verifyLessThan(expected,p.battery_max_discharge_bus_kw);
        end
        function hybridChecksBatteryShareRatherThanTotalBus(testCase)
            [p,s] = SeaplanePropBatteryTest.fixture();
            r = p.power_balance(s.verification.checks.power_capability(1).required_motor_shaft_hp,0.01,0,'climb');
            testCase.verifyGreaterThan(r.motor_bus_kw,p.battery_discharge_limit_bus_kw());
            testCase.verifyLessThan(r.battery_bus_kw,p.battery_discharge_limit_bus_kw());
            testCase.verifyGreaterThan(r.generator_bus_kw,0);
        end
        function commonTurbineFailureUsesSamePackLimit(testCase)
            p = SeaplanePropBatteryTest.fixture();
            shaft = 850*p.eta_motor*p.eta_inverter/0.7456998715822702;
            testCase.verifyError(@() p.power_balance(shaft,0.01,0,'climb', ...
                p.battery_initial_soc,0,0,0,'continuous',false,1),'C4:PowerUnavailable');
        end
        function energyProbeCannotIncreaseExplicitPackPower(testCase)
            p = SeaplanePropBatteryTest.fixture();
            before = p.battery_discharge_limit_bus_kw();
            p.battery_capacity_kwh = 100000;
            testCase.verifyEqual(p.battery_discharge_limit_bus_kw(),before,'AbsTol',1e-12);
        end
    end
    methods (Static, Access=private)
        function [p,s] = fixture()
            root = fileparts(mfilename('fullpath'));
            J = jsondecode(fileread(fullfile(root,'Concept4_reference_aircraft.json')));
            s = jsondecode(fileread(fullfile(root,'results','reference_208b','summary.json')));
            p = SeaplaneProp_Concept4(J);
            p.P_SL = s.motor_shaft_rating_hp;
            p.battery_capacity_kwh = s.installed_battery_capacity_kwh;
            p.battery_installed_mass_kg = s.OEW_breakdown_lb.prop_battery/2.20462262185;
        end
    end
end