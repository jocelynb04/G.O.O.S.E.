function out=hybrid_source_precheck(steps,obj,cfg)
%HYBRID_SOURCE_PRECHECK Prove capacity-independent failures conservatively.
% Use an optimistic lower weight from maximum possible prior turbine burn.
% Reject only if even the minimum demand over that weight interval fails.
    out=struct('feasible',true,'category',"none",'phase',"",'reason',"");
    burnUpper=0; assistLower=0; leg=steps(1).leg; H=obj.prop.hybrid;
    for k=1:numel(steps)
        z=steps(k);
        if z.leg~=leg, burnUpper=0; leg=z.leg; end
        lo=max(1,z.W_TO-burnUpper); hi=z.W_TO;
        weights=[lo,hi,hi];
        if z.b>0
            vertex=-z.c/(2*z.b);
            if vertex>lo && vertex<hi, weights(3)=vertex; end
        end
        raw=max(0,min(z.a+z.b*weights.^2+z.c*weights));
        if z.fraction>=0, raw=z.fraction*obj.prop.P_motor_peak; end
        gear=cfg.gearbox_hp_each*obj.prop.n_engines*z.f;
        reason="";
        if raw*cfg.shaft_efficiency>gear+1e-7, reason="shared gearbox capacity"; end
        if ~isnan(z.q) && lo/(z.q*obj.geom.S_ref)>=z.CLmax
            reason="stall even at optimistic fuel-burn weight";
        end
        if z.source=="electric"
            rating=obj.prop.P_motor_continuous;
            if z.peak, rating=obj.prop.P_motor_peak; end
            if raw>z.f*rating+1e-7, reason="motor shaft rating"; end
            if raw*.7457/(H.motor_efficiency*H.inverter_efficiency)>z.f*obj.prop.P_inverter_rated_kW+1e-7
                reason="inverter motoring throughput";
            end
            burnUpper=burnUpper+z.start_fuel_lb_hr*z.dt_min/60;
        else
            available=min(z.turbine_hp,gear/cfg.shaft_efficiency);
            aux=z.accessory_dc_kW/(.7457*.90);
            assist=0;
            if z.source=="hybrid"
                dcLimit=cfg.oei_assist_max_dc_kW;
                if string(z.name)=="Assisted go-around", dcLimit=Inf; end
                assist=min([z.f*obj.prop.P_motor_continuous, ...
                    z.f*obj.prop.P_inverter_rated_kW*H.motor_efficiency*H.inverter_efficiency/.7457, ...
                    dcLimit*H.motor_efficiency*H.inverter_efficiency/.7457]);
            end
            if z.source=="hybrid" && string(z.name)~="Assisted go-around" && raw+aux>available+1e-7
                assistLower=assistLower+z.dt_min;
                if assistLower>cfg.oei_assist_max_min+1e-9
                    reason="hybrid assist duration limit, even at optimistic fuel-burn weight";
                end
            end
            if aux>available+1e-7 || raw+aux>available+assist+1e-7
                reason="turbine propulsion plus accessory power, even at optimistic fuel-burn weight";
            end
            burnUpper=burnUpper+max(available*obj.prop.BSFC, ...
                cfg.turbine_idle_fuel_lb_hr_each*obj.prop.n_engines*z.f)*z.dt_min/60;
        end
        if strlength(reason)>0
            out=struct('feasible',false,'category',hybrid_failure_category(reason), ...
                'phase',string(z.name),'reason',reason);
            return
        end
    end
end
