function [WP_max, result] = constraint_water_takeoff(WS, obj, con_no)
%CONSTRAINT_WATER_TAKEOFF Integrate a calm-water run to lift-off.
% NACA TN 643 supplies the force-balance method. The hull resistance is
% provisional until model-specific resistance data are available.

    con = get_con(con_no, obj.cons);
    state = get_state(con.alt);
    cfg = obj.aero.get_config_polar(state, con);
    input = obj.constraint_settings.water_takeoff;
    W = obj.wts.W_TO;
    mass = W / 32.174;
    WS = reshape(WS, 1, []);
    wingArea = W ./ WS;

    % Include the resistance peak exactly in the speed grid.
    speedFraction = unique([linspace(0, 1, 161), input.hump_speed_fraction]).';
    liftOffSpeed = input.liftoff_stall_speed_factor .* sqrt(2 .* WS ./ (state.rho * cfg.CLmax));
    speed = speedFraction .* liftOffSpeed;
    liftCoefficient = cfg.CLmax / input.liftoff_stall_speed_factor^2;
    dragCoefficient = cfg.CD0 + cfg.K1*liftCoefficient^2 + cfg.K2*liftCoefficient;
    airDrag = 0.5 * state.rho .* speed.^2 .* wingArea .* dragCoefficient;
    waterDrag = W .* interp1([0, input.hump_speed_fraction, 1], ...
        [0, input.hump_resistance_weight_fraction, 0], speedFraction);
    resistance = airDrag + waterDrag;

    diameter = obj.geom.openvsp_reference.propeller_diameter_ft;
    diskArea = obj.prop.n_motors * pi * (diameter/2)^2;
    momentumFactor = 2 * state.rho * diskArea;
    powerFactor = 550 * input.disk_power_fraction;

    % Constant acceleration over the allowed distance gives a feasible
    % upper bound on required power. Bisect from zero to that bound.
    boundThrust = resistance + mass .* liftOffSpeed.^2 ./ (2 * con.distance_ft);
    boundInduced = (sqrt(speed.^2 + 4.*boundThrust./momentumFactor) - speed) ./ 2;
    upper = max(boundThrust .* (speed + boundInduced) ./ powerFactor, [], 1);
    lower = zeros(size(upper));
    for iteration = 1:24
        mid = (lower + upper) ./ 2;
        distance = run_at_power(mid, speedFraction, speed, liftOffSpeed, resistance, ...
            mass, momentumFactor, powerFactor);
        fits = distance <= con.distance_ft;
        upper(fits) = mid(fits);
        lower(~fits) = mid(~fits);
    end
    % Need the W/P_SL comparison to use the same power bases. The curve and
    % detailed water run will use the same battery limited shaft output.
    % Otherwise, a chart could imply 100% of motor hp is available for
    % electric takeoff
    prop = obj.prop;
    accessoryKW = obj.mission_assumptions.accessory_kw;

    batteryBusKW = prop.battery_discharge_bus_limit_kw();
    availableHP = prop.available_shaft_hp(batteryBusKW, accessoryKW);

    %Express the physical power requirement on the diagram's P_SL basis.

    availabilityFraction = availableHP / prop.P_SL;
    WP_max = (W./upper).*availabilityFraction;

    if nargout > 1
        [distance, seconds, netForce] = run_at_power(availableHP, speedFraction, ...
            speed, liftOffSpeed, resistance, mass, momentumFactor, powerFactor);
        result = struct('distance_ft',distance,'time_sec',seconds, ...
            'required_shaft_hp',upper,'available_shaft_hp',availableHP, ...
            'liftoff_ktas',liftOffSpeed * 3600 / 6076.115, ...
            'hump_ktas',input.hump_speed_fraction .* liftOffSpeed * 3600 / 6076.115, ...
            'minimum_net_force_lbf',min(netForce, [], 1),'pass',distance<=con.distance_ft);
    end
end

function [distance, seconds, netForce] = run_at_power(hp, speedFraction, speed, liftOffSpeed, resistance, mass, momentumFactor, powerFactor)
    % Actuator-disk momentum theory, with a specified shaft-to-disk factor.
    diskPower = powerFactor .* hp;
    inducedLower = zeros(size(speed));
    inducedUpper = inducedLower + (diskPower ./ momentumFactor).^(1/3);
    for iteration = 1:24
        induced = (inducedLower + inducedUpper) ./ 2;
        belowPower = momentumFactor .* induced .* (speed + induced).^2 < diskPower;
        inducedLower(belowPower) = induced(belowPower);
        inducedUpper(~belowPower) = induced(~belowPower);
    end
    induced = (inducedLower + inducedUpper) ./ 2;
    thrust = momentumFactor .* induced .* (speed + induced);
    netForce = thrust - resistance;
    runs = all(netForce > 0, 1);
    distance = inf(size(liftOffSpeed));
    seconds = distance;
    inverseAccel = mass ./ netForce(:,runs);
    distance(runs) = liftOffSpeed(runs) .* trapz(speedFraction, speed(:,runs) .* inverseAccel, 1);
    seconds(runs) = liftOffSpeed(runs) .* trapz(speedFraction, inverseAccel, 1);
end
