function thrust_lb = c4_water_disk_thrust(speed_fps, shaft_hp, density_slug_ft3, ...
    disk_area_ft2, power_transfer_fraction)
%C4_WATER_DISK_THRUST Fixed-power ideal actuator-disk sensitivity.
% Supply total nonoverlapping disk area and a justified disk/shaft power
% fraction. This uniform-flow model does not qualify installed propellers.
arguments
    speed_fps double {mustBeNonnegative,mustBeFinite}
    shaft_hp (1,1) double {mustBePositive,mustBeFinite}
    density_slug_ft3 (1,1) double {mustBePositive,mustBeFinite}
    disk_area_ft2 (1,1) double {mustBePositive,mustBeFinite}
    power_transfer_fraction (1,1) double {mustBePositive,mustBeLessThanOrEqual(power_transfer_fraction,1)}
end
disk_power = 550*shaft_hp*power_transfer_fraction;
factor = 2*density_slug_ft3*disk_area_ft2;
static_induced = (disk_power/factor)^(1/3);
thrust_lb = zeros(size(speed_fps));
for i = 1:numel(speed_fps)
    v = speed_fps(i);
    induced = fzero(@(u) factor*u*(v+u)^2-disk_power,[0,2*static_induced]);
    thrust_lb(i) = disk_power/(v+induced);
end
end
