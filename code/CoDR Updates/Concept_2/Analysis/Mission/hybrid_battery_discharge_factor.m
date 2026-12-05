function factor=hybrid_battery_discharge_factor(H,cfg)
% Multiplier on nominal BOL kWh in the terminal discharge power limit.
% Concept 1 applies its C-rate to retained capacity without the separate
% legacy voltage/power multipliers. Energy derating remains in SOC checks;
% charge power retains its independently declared legacy limits.
    if isfield(cfg,'battery_discharge_basis') && ...
            string(cfg.battery_discharge_basis)=="retained_capacity"
        factor=H.battery_end_of_life_capacity_fraction;
    else
        factor=cfg.battery_power_derating*cfg.battery_voltage_power_factor;
    end
    validateattributes(factor,{'numeric'},{'scalar','finite','positive','<=',1});
end
