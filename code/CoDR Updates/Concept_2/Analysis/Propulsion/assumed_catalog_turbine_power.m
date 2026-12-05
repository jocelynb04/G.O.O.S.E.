function [P_each,info]=assumed_catalog_turbine_power(engine,state,rating)
% Fixed reference hardware with an explicitly UNCALIBRATED ISA power lapse.
% No GE chart is reused. Density proportionality is a sensitivity assumption,
% not an engine deck, guaranteed conservative bound or hot-day prediction.
    validateattributes(state.alt,{'numeric'},{'scalar','real','finite','>=',0, ...
        '<=',engine.assumed_map_max_altitude_ft});
    local=get_state(state.alt); sea=get_state(0);
    isa=AircraftState(state.alt,0);
    isaC=isa.T_atm/1.8-273.15;
    if isfield(state,'oat_C') && ~isempty(state.oat_C)
        validateattributes(state.oat_C,{'numeric'},{'scalar','real','finite'});
        if abs(state.oat_C-isaC)>1e-6
            error('TtpaProp:OutsideTurbineMap', ...
                'PT6A-34 screening lapse is ISA only; no hot/cold-day engine map supplied.');
        end
    end
    switch string(rating)
        case "takeoff", limit=engine.takeoff_hp_each;
        case "max_continuous", limit=engine.continuous_hp_each;
        otherwise
            error('TtpaProp:UndefinedRating','Unsupported turbine rating: %s.',string(rating));
    end
    hc=engine.assumed_flat_rating_altitude_ft;
    exponent=engine.assumed_density_lapse_exponent;
    validateattributes(hc,{'numeric'},{'scalar','real','finite','>=',0, ...
        '<=',engine.assumed_map_max_altitude_ft});
    validateattributes(exponent,{'numeric'},{'scalar','real','finite','positive'});
    flat=get_state(hc);
    fraction=min(1,((local.rho/sea.rho)/(flat.rho/sea.rho))^exponent);
    P_each=limit*fraction;
    info=struct('engine',string(engine.name),'oat_C',isaC,'altitude_ft',state.alt, ...
        'rating',string(rating),'basis',string(engine.power_basis), ...
        'performance_validated',false,'assumed_fraction',fraction);
end
