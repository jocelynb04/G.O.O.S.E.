function out = c4_water_run(speed_fps, thrust_lb, air_drag_lb, water_drag_lb, weight_lb, direction)
%C4_WATER_RUN Integrate a supplied whole-run force schedule in calm water.
% Use ascending speed, with data through every regime and no extrapolation.
arguments
    speed_fps (:,1) double {mustBeFinite,mustBeNonnegative}
    thrust_lb (:,1) double {mustBeFinite}
    air_drag_lb (:,1) double {mustBeFinite,mustBeNonnegative}
    water_drag_lb (:,1) double {mustBeFinite,mustBeNonnegative}
    weight_lb (1,1) double {mustBePositive,mustBeFinite}
    direction (1,1) string {mustBeMember(direction,["takeoff","landing"])}
end
n = numel(speed_fps);
if n < 2 || any(diff(speed_fps)<=0) || any([numel(thrust_lb), ...
        numel(air_drag_lb),numel(water_drag_lb)]~=n)
    error('C4:WaterRunInput','Supply aligned force data at strictly increasing speeds.');
end
if direction=="takeoff" && speed_fps(1)~=0
    error('C4:WaterRunInput','Takeoff force coverage must begin at zero speed.');
end
speed = speed_fps;
force = thrust_lb-air_drag_lb-water_drag_lb;
if direction=="landing"
    speed = flipud(speed);
    force = -flipud(force);
end
out = struct('status',"CONDITIONAL_ON_FORCE_DATA",'direction',direction, ...
    'speed_fps',speed, ...
    'acceleration_magnitude_fps2',32.174*force/weight_lb, ...
    'distance_ft',nan,'time_s',nan,'distance_history_ft',[],'time_history_s',[]);
if any(force<=0)
    out.status = "NONPOSITIVE_NET_FORCE";
    return
end
% Integrate each interval with piecewise linear force and positive speed increment.
ds = zeros(n-1,1);
dt = ds;
for k = 1:n-1
    lo = min(speed(k:k+1));
    hi = max(speed(k:k+1));
    acceleration = out.acceleration_magnitude_fps2(k:k+1);
    slope = diff(acceleration)/diff(speed(k:k+1));
    accel = @(v) acceleration(1)+slope*(v-speed(k));
    dt(k) = integral(@(v) 1./accel(v),lo,hi);
    ds(k) = integral(@(v) v./accel(v),lo,hi);
end
out.distance_history_ft = [0;cumsum(ds)];
out.time_history_s = [0;cumsum(dt)];
out.distance_ft = out.distance_history_ft(end);
out.time_s = out.time_history_s(end);
end
