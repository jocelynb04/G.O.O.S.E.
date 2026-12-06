classdef TtpaProp < PropulsionBase2
% DHBPROP  Disributed hybrid boat propulsion model.
%
% Power Path: fuel -> turboshaft -> generator -> rectifier -> DC Bus ->
%             inverter -> distributed electric motors -> propellers
%             battery <-> DC Bus

    properties
        engine_type = "Series hybrid-electric: generator + battery + distributed motors"
        P_SL = NaN
        n_motors
        n_generators
        n_engines                    % Alias for n_generators (turboshaft count)
        generator_engine_shaft_power_sl_hp_each % independent of motor rating
        
        % Efficiency chain parameters
        BSFC                         % [lbm/(hp*hr)] at rated turboshaft output
        generator_continuous_fraction
        motor_continuous_fraction
        generator_lapse_exponent
        eta_generator
        eta_rectifier
        eta_inverter
        eta_motor
        eta_battery_discharge
        eta_battery_charge
        
        % Battery properties
        battery_capacity_kwh
        battery_initial_soc
        battery_min_soc
        battery_max_soc
        battery_max_charge_bus_kw
        battery_max_discharge_bus_kw
        
        % Specific power densities (kW/kg) and mass parameters
        battery_specific_energy_kwh_per_kg
        battery_specific_power_kw_per_kg
        motor_specific_power_kw_per_kg
        inverter_specific_power_kw_per_kg
        generator_specific_power_kw_per_kg
        turboshaft_specific_power_kw_per_kg
        motor_drive_dry_mass_kg_each = NaN % Integrated motor/controller unit [kg]
        propeller_mass_kg_each
        
        % Propeller efficiencies
        eta_p_cruise
        eta_p_loiter
        eta_p_climb
        
        P_TO_over_P_max_continuous
        
        % Engine-size regression (retained for compatibility / generators)
        engine_scaling_class
        k_W_engine
        n_W_engine
        k_L_engine
        n_L_engine
        bhp_range

        % Add turbine stuff
        turbine_reference
        turbine_performance
        generator_reference
        accessory_kw

        % Component-specific ratings/maps could be included here for
        % specific hardware.
        motor_continuous_hp_total = NaN;
        motor_peak_duration_min = Inf;

        % Function -> altitude_ft available continuous shaft hp per
        % engine. Must already include the selected engine's continuous
        % rating and lapse.
        generator_power_map = [];

        % Function -> shaft_hp_each, altitude_ft fuel lb/hr per engine.
        % Must include part-load behavior and minimum running fuel flow.
        generator_fuel_map = [];
    end
    properties (Dependent)
        P_engine
        % Rated shaft power of ONE motor [hp]. P_SL / n_motors.
    end
    methods (Access = private)
        %% Rating Factor
        function f = rating_factor(obj, rating)
            switch string(rating)
                case "takeoff"
                    f = 1;
                case "max_continuous"
                    f = 1 / obj.P_TO_over_P_max_continuous;
                otherwise
                    error('DhbProp:UndefinedRating', ...
                        'Power rating "%s" is not defined.', string(rating));
            end
        end
    end
    methods
        %% Constructor
        function obj = TtpaProp(json_path)
            arguments
                json_path {mustBeTextScalar, mustBeNonzeroLengthText}
            end

            % find json file and propulsion section
            J = jsondecode(fileread(json_path));
            P = J.propulsion;
            
            % Architecture check & basic counts
            obj.n_motors   = P.n_motors;
            obj.n_generators = P.n_generators;
            obj.n_engines  = P.n_generators;  % Turboshaft count
            
            obj.P_SL       = P.P_SL_hp;
            if isfield(P,'generator_engine_shaft_power_sl_hp_each')
                obj.generator_engine_shaft_power_sl_hp_each=P.generator_engine_shaft_power_sl_hp_each;
            else
                obj.generator_engine_shaft_power_sl_hp_each=P.P_SL_hp/P.n_generators;
            end
            obj.BSFC       = P.BSFC_lb_per_hp_hr;
            
            % Efficiencies
            obj.generator_continuous_fraction = P.generator_continuous_fraction;
            obj.motor_continuous_fraction     = P.motor_continuous_fraction;
            obj.generator_lapse_exponent      = P.generator_lapse_exponent;
            obj.eta_generator                 = P.generator_efficiency;
            obj.eta_rectifier                 = P.rectifier_efficiency;
            obj.eta_inverter                  = P.inverter_efficiency;
            obj.eta_motor                     = P.motor_efficiency;
            obj.eta_battery_discharge         = P.battery_discharge_efficiency;
            obj.eta_battery_charge            = P.battery_charge_efficiency;
            
            % Battery specs with MATLAB-compatible field checks
            obj.battery_capacity_kwh          = P.battery_capacity_kwh;
            obj.battery_initial_soc           = P.battery_initial_soc;
            obj.battery_min_soc               = P.battery_min_soc;
            if isfield(P, 'battery_max_soc')
                obj.battery_max_soc           = P.battery_max_soc;
            else
                obj.battery_max_soc           = 1.0;
            end
            obj.battery_max_charge_bus_kw     = P.battery_charge_power_limit_kw;
            obj.battery_max_discharge_bus_kw  = P.battery_discharge_power_limit_kw;
            
            % Specific powers & weights
            obj.battery_specific_energy_kwh_per_kg  = P.battery_specific_energy_kwh_per_kg;
            obj.battery_specific_power_kw_per_kg    = P.battery_specific_power_kw_per_kg;
            obj.motor_specific_power_kw_per_kg      = P.motor_specific_power_kw_per_kg;
            obj.inverter_specific_power_kw_per_kg   = P.inverter_specific_power_kw_per_kg;
            obj.generator_specific_power_kw_per_kg  = P.generator_specific_power_kw_per_kg;
            obj.turboshaft_specific_power_kw_per_kg = P.turboshaft_specific_power_kw_per_kg;
            obj.propeller_mass_kg_each              = P.propeller_mass_kg_each;
            if isfield(P,'motor_drive')
                drive = P.motor_drive;
                unitMass = drive.dry_mass_kg_each;
                validateattributes(unitMass,{'numeric'},{'scalar','real','finite','positive'});
                obj.motor_drive_dry_mass_kg_each = unitMass;

                unitKW = drive.published_continuous_shaft_power_kw_each;
                factor = drive.installation_power_factor;
                validateattributes(unitKW, {'numeric'}, {'scalar', 'real', 'finite', 'positive'});
                validateattributes(factor, {'numeric'}, {'scalar', 'real', 'finite', '>', 0, '<=', 1});

                obj.motor_continuous_hp_total = obj.n_motors * unitKW * factor / 0.74569987;
                % Use credited continuous rating as the aircraft motor
                % ceiling. No additional transient motor output is assumed.
                obj.P_SL = obj.motor_continuous_hp_total;
                obj.motor_continuous_fraction = 1.0;
                obj.motor_peak_duration_min = 0;
                % Setting this to zero just avoids implying that another
                % transient rating has been established
            end
            
            obj.eta_p_cruise                 = P.eta_p_cruise;
            obj.eta_p_loiter                 = P.eta_p_loiter;
            obj.eta_p_climb                  = P.eta_p_climb;
            obj.P_TO_over_P_max_continuous   = P.P_TO_over_P_max_continuous;
            
            % Regression parameters
            obj.engine_scaling_class       = string(P.engine_scaling_class);
            obj.k_W_engine                 = P.engine_weight_coefficient;
            obj.n_W_engine                 = P.engine_weight_exponent;
            obj.k_L_engine                 = P.engine_length_coefficient;
            obj.n_L_engine                 = P.engine_length_exponent;
            obj.bhp_range                  = P.bhp_range_of_validity;
            % Selected turbine hardware and assumed performance
            obj.turbine_reference = P.turbine_reference;
            obj.turbine_performance = P.turbine_performance;
            obj.generator_reference = P.generator_reference;
            obj.accessory_kw = J.mission_assumptions.accessory_kw;

            % Derived compatibility value for existing reports. This is
            % turbine shaft horsepower
            obj.generator_engine_shaft_power_sl_hp_each = obj.turbine_reference.continuous_shaft_kw_each / 0.74569987;

            validateattributes(obj.turbine_reference.continuous_shaft_kw_each, {'numeric'}, {'scalar','real','finite','positive'});

            validateattributes(obj.turbine_reference.dry_mass_kg_each, {'numeric'}, {'scalar','real','finite','positive'});

            validateattributes(obj.generator_reference.shaft_input_limit_kw_each, {'numeric'}, {'scalar','real','finite','positive'});

            validateattributes(obj.generator_reference.continuous_bus_limit_kw_each, {'numeric'}, {'scalar','real','finite','positive'});

            validateattributes(obj.generator_reference.dry_mass_kg_each, {'numeric'}, {'scalar','real','finite','positive'});

            validateattributes(obj.turbine_performance.installation_power_factor, {'numeric'}, {'scalar','real','finite', '>', 0, '<=', 1});

        end
        
        %% Power Per Motor
        function val = get.P_engine(obj)
            val = obj.P_SL / obj.n_motors;
        end
        
        %% Regression Guard
        function bhp = rated_bhp_per_engine(obj)
            bhp = obj.generator_engine_shaft_power_sl_hp_each;
            if isnan(bhp)
                error('DhbProp:PowerNotSet', 'PSL not set yet');
            elseif (bhp < obj.bhp_range(1)) || (bhp > obj.bhp_range(2))
                warning('DhbProp:BhpOutOfRange', 'outside bhp_range');
            end
        end
        function kw = turbine_available_shaft_kw_each(obj, altitude_ft)
            validateattributes(altitude_ft, {'numeric'}, {'scalar','real','finite', '>=', 0, '<=', 10000});
            
            ref = obj.turbine_reference;
            perf = obj.turbine_performance;
            switch string(perf.power_model)
                case "assumed_ISA_lapse"
                    base = 1 - 6.8756e-6 * altitude_ft;
                    sigma = base^4.25588;
                    
                    kw = ref.continuous_shaft_kw_each*sigma^perf.lapse_exponent;

                otherwise
                    error('PSC:TurbineModel', 'Unsupported turbine power model: %s', string(perf.power_model));
            end

            kw = kw * perf.installation_power_factor;
            kw = min(kw, ref.continuous_shaft_kw_each);
        end
        %% Generator Available Power at Altitude
        function bus_kw = generator_available_bus_kw(obj, altitude_ft, failed_generators)

            arguments 
                obj
                altitude_ft (1,1) double {mustBeFinite}
                failed_generators (1,1) double {mustBeInteger, mustBeNonnegative} = 0
            end

            assert(failed_generators <= obj.n_generators, 'PSC:GeneratorCount', 'Too many failed generators.');

            operating = obj.n_generators - failed_generators;

            if operating == 0
                bus_kw = 0;
                return
            end

            turbineKWEach = obj.turbine_available_shaft_kw_each(altitude_ft);

            % Mechanical capacity of the generator and coupling
            generatorShaftKWEach = min(turbineKWEach, obj.generator_reference.shaft_input_limit_kw_each);

            % Generator and rectifier losses are applied at once
            busKWEach = generatorShaftKWEach * obj.eta_generator * obj.eta_rectifier;

            % Independent continuous DC-ouput ceiling
            busKWEach = min(busKWEach, obj.generator_reference.continuous_bus_limit_kw_each);

            bus_kw = operating * busKWEach;
        end
        
        %% Motor Bus Power Required
        function bus_kw = motor_bus_kw(obj, shaft_power_hp)
            hp_to_kw = 0.74569987;
            bus_kw = shaft_power_hp * hp_to_kw / (obj.eta_motor * obj.eta_inverter);
        end

        function busKW = battery_discharge_bus_limit_kw(obj)
            batteryMassKG = obj.battery_mass_lb() / 2.20462262;

            powerBasedLimitKW = batteryMassKG * obj.battery_specific_power_kw_per_kg * obj.eta_battery_discharge;

            busKW = min(obj.battery_max_discharge_bus_kw, powerBasedLimitKW);
        end

        function hp = available_shaft_hp(obj, sourceBusKW, accessoryKW)
            propulsionBusKW = max(0, sourceBusKW - accessoryKW);

            supplyLimitedHP = propulsionBusKW / obj.motor_bus_kw(1);

            hp = min(obj.motor_rating_hp(false), supplyLimitedHP);
        end
        % The two functions above separate motor mechanical capacity,
        % electrical supply at the DC bus, and the propulsion output after
        % accessories and motor losses. The current model treats the 800 kw
        % rating as bus output and accounts for battery discharge losses
        % when it updates the stored energy.
        
        %% Installed Mass Breakdown (Series Hybrid Components)
        function masses = installed_mass_breakdown(obj)
            hp_to_kw = 0.74569987;
            kg_to_lb = 2.20462262;
            
            shaft_kw = obj.P_SL * hp_to_kw;
            bus_kw = obj.motor_bus_kw(obj.P_SL);
            
            % Fixed installed hardware mass, independent of operating power
            turbineTotalKG = obj.n_generators * obj.turbine_reference.dry_mass_kg_each;

            generatorTotalKG = obj.n_generators * obj.generator_reference.dry_mass_kg_each;
            
            battery_lb = obj.battery_mass_lb();

            motors_lb = shaft_kw / obj.motor_specific_power_kw_per_kg * kg_to_lb;
            motor_inverters_lb = bus_kw / obj.inverter_specific_power_kw_per_kg * kg_to_lb;
            if isfinite(obj.motor_drive_dry_mass_kg_each)
                % The complete reference unit includes its inverter.
                motors_lb = obj.n_motors * obj.motor_drive_dry_mass_kg_each * kg_to_lb;
                motor_inverters_lb = 0;
            end

            masses = struct(...
                'battery_lb', battery_lb, ...
                'motors_lb', motors_lb, ...
                'motor_inverters_lb', motor_inverters_lb, ...
                'generators_lb', generatorTotalKG * kg_to_lb, ...
                'turboshafts_lb', turbineTotalKG * kg_to_lb, ...
                'propellers_lb', (obj.n_motors * obj.propeller_mass_kg_each) * kg_to_lb ...
            );
        end
        
        function bat_lb = battery_mass_lb(obj)
            % Installed battery hardware follows its declared output
            % rating. Changing motor power alone must not silently resize
            % the battery.
            energy_mass_kg = obj.battery_capacity_kwh / obj.battery_specific_energy_kwh_per_kg;

            power_mass_kg = obj.battery_max_discharge_bus_kw / (obj.eta_battery_discharge * obj.battery_specific_power_kw_per_kg);

            bat_lb = max(energy_mass_kg, power_mass_kg) * 2.20462262;
        end
        
        %% Engine Weight & Length (Raymer Regressions)
        function [W_total, W_each] = engine_weight(obj)
            W_each  = obj.turbine_reference.dry_mass_kg_each * 2.20462262;
            W_total = obj.n_generators * W_each;
        end
        
        function L = engine_length(obj)
            % Convert to feet since RR is fake and unamerican
            L   = obj.turbine_reference.length_m_each / 0.3048;
        end
        
        function fraction = power_lapse(obj, state, rating, failed_generators)
            arguments
                obj
                state
                rating
                failed_generators (1,1) double {mustBeInteger, mustBeNonnegative} = 0
            end
            
            assert(any(string(rating) == ["takeoff", "max_continuous"]), 'PSC:Rating', 'Unsupported power rating.');

            busKW = obj.generator_available_bus_kw(state.alt, failed_generators);

            availableHP = obj.available_shaft_hp(busKW, obj.accessory_kw);

            fraction = availableHP / obj.P_SL;
        end

        function fraction = power_ratio(obj, state, con)
            validateattributes(con.power_setting, {'numeric'}, {'scalar', 'real', 'finite', '>=', 0, '<=', 1});

            generatorKW = obj.generator_available_bus_kw(state.alt, double(con.oei));

            % Same definition as cruise, fraction of source DC output
            sourceBusKW = con.power_setting * generatorKW;

            availableHP = obj.available_shaft_hp(sourceBusKW, obj.accessory_kw);

            fraction = availableHP / obj.P_SL;
        end

        %% BSFC & Propeller Efficiency
        % Fuel per propeller-shaft hp-hour after electrical conversion losses.
        function C_bhp = C_bhp(obj, ~)
            C_bhp = obj.BSFC / (obj.eta_generator * obj.eta_rectifier * obj.eta_inverter * obj.eta_motor);
        end
        
        function eta_p = prop_eff(obj, ~, miss_seg)
            switch lower(string(miss_seg.type))
                case "loiter"
                    eta_p = obj.eta_p_loiter;
                case "cruise"
                    eta_p = obj.eta_p_cruise;
                case {"climb", "climb_gradient"}
                    eta_p = obj.eta_p_climb;
                otherwise
                    error('DhbProp:UndefinedSegment', ...
                        'Propeller efficiency is not defined for segment "%s".', ...
                        string(miss_seg.type));
            end
        end

        function hp = motor_rating_hp(obj, peak)
            if isfinite(obj.motor_continuous_hp_total)
                % Hardware-specific continuous ceiling.
                % This study credits no additional transient output.
                hp = min(obj.P_SL, obj.motor_continuous_hp_total);
            elseif peak
                % Legacy behavior for configurations without a hardware
                % rating.
                hp = obj.P_SL;
            else
                hp = obj.P_SL * obj.motor_continuous_fraction;
            end
        end

        function lb_per_hr = generator_fuel_lb_per_hr(obj, bus_kw, altitude_ft, operating)
            % Convert generator electrical output into engine fuel flow.
            % Keeping this calculation in the propulsion model lets the
            % mission request fuel flow without duplication of conversion
            % efficiencies or assuming that fuel consumption is constant at
            % every operating point

            % Reject invalid electrical output and engine counts before
            % calculating shaft demand. Negative power requires a separate
            % operating model.
            validateattributes(bus_kw, {'numeric'}, {'scalar', 'real', 'finite', 'nonnegative'});

            validateattributes(operating, {'numeric'}, {'scalar', 'integer', 'nonnegative', '<=', obj.n_generators});

            if bus_kw == 0
                % Preliminary model assumes engines are off when generator
                % output is zero. A running engine still burns fuel at
                % idle, so this must change if the operating policy will
                % keep engines running, this is a spring problem lol
                lb_per_hr = 0;
                return
            end

            % Positive electrical output requires at least one operating
            % engine. This also prevents division by zero in the shaft
            % power calculation.
            assert(operating > 0, 'PSC:FuelWithoutEngine', 'Positive generator output with no operating engines dummy');

            availableBusKW = obj.generator_available_bus_kw(altitude_ft, obj.n_generators - operating);

            assert(bus_kw <= availableBusKW + 1e-6, 'PSC:GeneratorOverload', 'Requested generator output exceeds available output');

            % Electrical bus output is lower than engine shaft input
            % because the generator and rectifier will lose energy. Divide
            % those efficiencies to recover required mechanical input.
            % Divide by the operating engine count to obtain the demand per
            % engine. This assumes that identical engines will be sharing
            % the electrical load equally. 
            shaft_hp_each = bus_kw / (operating * 0.74569987 * obj.eta_generator * obj.eta_rectifier);

            switch string(obj.turbine_performance.fuel_model)
                case "constant_BSFC_assumption"
                    lb_per_hr_each = shaft_hp_each * obj.BSFC;
                otherwise
                    error('PSC:FuelModel', 'Unsupported turbine fuel model: %s', string(obj.turbine_performance.fuel_model));
            end

            %Catch missing or out-of-range map results
            validateattributes(lb_per_hr_each, {'numeric'}, {'scalar', 'real', 'finite', 'nonnegative'});

            % Spit out total fuel flow for all operating generator engines.
            % The mission multiplies this rate by timestep duration in
            % hours to obtain the fuel burned during that timestep.
            lb_per_hr = operating * lb_per_hr_each;
        end
    end
end


