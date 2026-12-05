function out=hybrid_battery_power_floor(obj,W,demands,contexts,cases,required,staticRequired,cfg)
% Concept-1-style power/allowed-rate sizing using CURRENT Concept 2 limits.
% The declared discharge factor distinguishes retained-capacity C-rates
% from legacy BOL derated C-rates. Mission fuel burn is
% bounded optimistically so this remains a lower bound, not an oversized
% full-MTOW arrival assumption. Exact mission/SOC/static checks follow.
    H=obj.prop.hybrid; floorE=0; peak=0; continuous=0; binding="";
    derate=hybrid_battery_discharge_factor(H,cfg);
    for k=find(staticRequired)
        d=demands{k}; c=d.condition; src=string(c.power_source);
        if c.type=="landing" || src=="turbine", continue; end
        x=contexts{k}; tc=c; tc.power_source="turbine";
        if src=="electric"
            x.turbines_running=false; x.turbine_accessory_hp=0; x.turbine_charge_hp=0;
        end
        a=obj.prop.constraint_power_available(get_state(c.alt),tc,x);
        residual=max(0,W*d.hp_per_lbf-a.turbine_hp);
        dc=residual/a.shaft_efficiency*.7457/(H.motor_efficiency*H.inverter_efficiency) ...
            +contexts{k}.accessory_dc_kW;
        record(dc,~c.max_continuous,contexts{k}.battery_survival_fraction,"constraint: "+c.name);
    end
    for ic=find(required)
        steps=cases(ic).steps; burnUpper=0; leg=steps(1).leg;
        for k=1:numel(steps)
            z=steps(k);
            if z.leg~=leg, burnUpper=0; leg=z.leg; end
            lo=max(1,z.W_TO-burnUpper); hi=z.W_TO; weights=[lo,hi];
            if z.b>0
                vertex=-z.c/(2*z.b);
                if vertex>lo && vertex<hi, weights(end+1)=vertex; end %#ok<AGROW>
            end
            raw=max(0,min(z.a+z.b*weights.^2+z.c*weights));
            if z.fraction>=0, raw=z.fraction*obj.prop.P_motor_peak; end
            if z.source=="electric"
                dc=raw*.7457/(H.motor_efficiency*H.inverter_efficiency) ...
                    +z.accessory_dc_kW+z.restart_dc_kW;
                record(dc,z.peak,z.fb,string(cases(ic).name)+": "+z.name);
                burnUpper=burnUpper+z.start_fuel_lb_hr*z.dt_min/60;
            else
                available=min(z.turbine_hp,cfg.gearbox_hp_each*obj.prop.n_engines*z.f/cfg.shaft_efficiency);
                if z.source=="hybrid"
                    motor=max(0,raw+z.accessory_dc_kW/(.7457*.9)-available);
                    record(motor*.7457/(H.motor_efficiency*H.inverter_efficiency),false,z.fb, ...
                        string(cases(ic).name)+": "+z.name);
                end
                burnUpper=burnUpper+max(available*obj.prop.BSFC, ...
                    cfg.turbine_idle_fuel_lb_hr_each*obj.prop.n_engines*z.f)*z.dt_min/60;
            end
        end
    end
    out=struct('minimum_nominal_kWh',floorE,'peak_DC_kW',peak, ...
        'continuous_DC_kW',continuous,'binding_condition',binding, ...
        'basis',"power / declared C-rate and discharge factor; nominal BOL result; exact SOC validation required");
    function record(dc,isPeak,fb,label)
        C=cfg.battery_continuous_C;
        if isPeak, C=cfg.battery_peak_C; peak=max(peak,dc);
        else, continuous=max(continuous,dc); end
        need=dc/(C*derate*fb);
        if need>floorE, floorE=need; binding=label; end
    end
end
