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
        
        %% Generator Available Power at Altitude
        function bus_kw = generator_available_bus_kw(obj, altitude_ft, failed_generators)
            arguments
                obj
                altitude_ft (1,1) double {mustBeFinite}
                failed_generators (1,1) double {mustBeInteger, mustBeNonnegative}= 0
            end

            assert(failed_generators <= obj.n_generators, 'PSC:GeneratorCount', 'Too many failed generators');

            operating = obj.n_generators - failed_generators;

            if operating == 0
                bus_kw = 0; 
                return
            end

            if isempty(obj.generator_power_map)
                % Preliminary ISA fallback. This turbine deck has not yet
                % been fully validated
                base = 1 - 6.8756e-6 * altitude_ft;
                assert(base > 0, 'PSC:Atmosphere', 'Altitude outside the fallback atmosphere model');
                
                sigma = base^4.25588;
                hp_each = obj.generator_engine_shaft_power_sl_hp_each * obj.generator_continuous_fraction * sigma^obj.generator_lapse_exponent;

            else
                hp_each = obj.generator_power_map(altitude_ft);
            end

            validateattributes(hp_each, {'numeric'}, {'scalar', 'real', 'finite', 'nonnegative'});

            bus_kw = operating * hp_each * 0.74569987 * obj.eta_generator * obj.eta_rectifier;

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
            
            % Total peak generator/turboshaft power sized accounting for continuous fraction
            engine_kw = obj.n_generators * obj.generator_engine_shaft_power_sl_hp_each * hp_to_kw;
            
            % Derating an installed engine must not make its physical mass
            % disappear
            turboshaft_sized_kw = engine_kw;
            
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
                'generators_lb', (engine_kw / obj.generator_specific_power_kw_per_kg) * kg_to_lb, ...
                'turboshafts_lb', (turboshaft_sized_kw / obj.turboshaft_specific_power_kw_per_kg) * kg_to_lb, ...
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
            bhp = obj.rated_bhp_per_engine();
            W_each  = obj.k_W_engine * bhp .^ obj.n_W_engine;
            W_total = W_each * obj.n_engines;
        end
        
        function L = engine_length(obj)
            bhp = obj.rated_bhp_per_engine();
            L   = obj.k_L_engine * bhp .^ obj.n_L_engine;
        end
        
        function fraction = power_lapse(obj, state, rating, failed_generators)
            arguments
                obj
                state
                rating
                failed_generators (1,1) double = 0
            end
            % Sustained power uses the generators. Apply both bus and motor limits.
            bus_kw = obj.generator_available_bus_kw(state.alt, failed_generators);
            generator_fraction = bus_kw / obj.motor_bus_kw(obj.P_SL);
            motor_fraction = obj.rating_factor(rating);

            if string(rating) == "max_continuous"
                motor_fraction = min(motor_fraction, obj.motor_rating_hp(false) / obj.P_SL);
                % Limit available power by both generator supply and motor
                % rating. Continuous operatino uses the lower of the
                % assumed continuous fraction and any specified
                % component-specific continuous horsepower limit. This will
                % prevent a higher peak motor rating from overstating
                % sustained power
            end

            fraction = min(generator_fraction, motor_fraction);
        end

        function fraction = power_ratio(obj, state, con)
            rating = "takeoff";
            if con.max_continuous || con.type == "cruise_speed"
                rating = "max_continuous";
            end
            fraction = con.power_setting * obj.power_lapse(state, rating, double(con.oei));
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

            % Electrical bus output is lower than engine shaft input
            % because the generator and rectifier will lose energy. Divide
            % those efficiencies to recover required mechanical input.
            % Divide by the operating engine count to obtain the demand per
            % engine. This assumes that identical engines will be sharing
            % the electrical load equally. 
            shaft_hp_each = bus_kw / (operating * 0.74569987 * obj.eta_generator * obj.eta_rectifier);

            if isempty(obj.generator_fuel_map)
                % Preliminary simplified model -> hp * lb/(hp*hr) = lb/hr
                % per engine.
                % Constant BSFC won't capture idle fuel, part-load
                % penalties, temperature effects, or changes in efficiency
                % with altitude. Right now, my only concern would be the
                % changes in efficiency with altitude, but I'm too tired to
                % worry about that at this point broski.
                lb_per_hr_each = shaft_hp_each * obj.BSFC;
            else
                % Hopefully we can use selected engine in the future. The
                % supplied function must return fuel flow in lb/hr per
                % engine for the requested shaft power and altitude. It
                % should reject operating points outside of the validated
                % engine map instead of just extrapolating.
                lb_per_hr_each = obj.generator_fuel_map(shaft_hp_each, altitude_ft);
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


