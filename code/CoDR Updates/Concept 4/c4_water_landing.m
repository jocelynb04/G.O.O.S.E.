function out = c4_water_landing(run, obstacle_ft, flare_entry_ft, path_deg, flare_ft)
%C4_WATER_LANDING Combine a straight approach, supplied flare and water run.
% The run must start at the supplied touchdown speed and end at the defined
% landing endpoint. Flare distance and touchdown dynamics require separate data.
arguments
    run (1,1) struct
    obstacle_ft (1,1) double {mustBePositive,mustBeFinite}
    flare_entry_ft (1,1) double {mustBeNonnegative,mustBeFinite}
    path_deg (1,1) double {mustBePositive,mustBeLessThan(path_deg,90)}
    flare_ft (1,1) double {mustBeNonnegative,mustBeFinite}
end
if run.direction~="landing"
    error('C4:WaterLandingRun','Supply a landing water run.');
end
if flare_entry_ft>obstacle_ft
    error('C4:WaterLandingPath','Flare entry is above the obstacle datum.');
end
approach = (obstacle_ft-flare_entry_ft)/tand(path_deg);
out = struct('status',run.status,'approach_ft',approach,'flare_ft',flare_ft, ...
    'water_ft',run.distance_ft,'total_ft',approach+flare_ft+run.distance_ft);
end
