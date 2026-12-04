function out = c4_water_takeoff(run, thrust_lb, q_area_lb, cd0, k, weight_lb, ...
    height_ft, shaft_hp, prop, soc_entry)
%C4_WATER_TAKEOFF Combine supplied water-run forces with a constant-speed climb.
% Thrust is installed thrust at the final water-run speed and supplied shaft power.
% Supply the sized propulsion object and thrust schedule at constant shaft power.
% Instantaneous rotation to the climb path is an optimistic transition assumption.
out = struct('status',run.status,'airborne_ft',nan,'total_ft',nan, ...
    'bus_energy_kwh',nan,'soc_exit',nan,'climb_angle_deg',nan);
if run.direction~="takeoff"
    error('C4:WaterTakeoffRun','Supply a takeoff water run.');
end
validateattributes(shaft_hp,{'double'},{'scalar','positive','finite'});
bus_kw = prop.motor_bus_kw(shaft_hp);
if shaft_hp>prop.P_SL*prop.motor_continuous_fraction || ...
        bus_kw>prop.battery_discharge_limit_bus_kw()
    out.status = "ELECTRIC_ONLY_POWER_LIMIT_EXCEEDED";
    return
end
if ~isfinite(run.time_s), return; end
speed = run.speed_fps(end);
if thrust_lb*speed > 550*shaft_hp*(1+1e-8)
    error('C4:WaterTakeoffThrust','Thrust power exceeds supplied motor shaft power.');
end
% L=W*cos(gamma) and T-D=W*sin(gamma), with thrust along the flight path.
residual = @(gamma) thrust_lb-q_area_lb*(cd0+k*(weight_lb*cos(gamma)/q_area_lb)^2) ...
    -weight_lb*sin(gamma);
if residual(0)<=0
    out.status = "NO_POSITIVE_CLIMB_AT_LIFTOFF_SPEED";
    return
end
gamma = fzero(residual,[0,pi/2]);
out.climb_angle_deg = rad2deg(gamma);
out.airborne_ft = height_ft/tan(gamma);
out.total_ft = run.distance_ft+out.airborne_ft;
out.bus_energy_kwh = bus_kw*(run.time_s+height_ft/(speed*sin(gamma)))/3600;
out.soc_exit = soc_entry-out.bus_energy_kwh/ ...
    (prop.battery_capacity_kwh*prop.eta_battery_discharge);
if out.soc_exit<prop.J.propulsion.battery_min_soc
    out.status = "SOC_FLOOR_EXCEEDED";
end
end
