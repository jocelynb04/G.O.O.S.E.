function out = run_concept4_propeller_thrust_screen(output_dir)
% RUN_CONCEPT4_PROPELLER_THRUST_SCREEN
% PRELIMINARY, CONDITIONAL momentum-theory thrust estimates for Concept 4.
%
% Candidate: six THREE-BLADE constant-speed/variable-pitch propellers,
% each 6 ft DIAMETER (3 ft blade radius), 1900 RPM, 150 shp per propeller.
% Total power available at propeller shafts is assumed to be 900 shp.
%
% An actuator disk has NO blade geometry. Therefore, this model does NOT
% demonstrate that three real blades can absorb 150 shp at 1900 RPM.
% The 0.70/0.80/0.90 factors are hypothetical SHAFT-TO-IDEAL-WAKE POWER
% fractions, NOT constant propulsive efficiencies or measured prop data.
% This script does NOT calculate/verify water-takeoff distance.
%
% Usage:
%   out = run_concept4_propeller_thrust_screen();
%   out = run_concept4_propeller_thrust_screen(''); % no file output
%
% Equations (axial actuator disk):
%   P_wake = 2*rho*A*vi*(V+vi)^2
%   T      = 2*rho*A*vi*(V+vi)
% Here vi is induced velocity at disk, V is upstream airspeed (ft/s),
% A is the disk area PER propeller, rho is air mass density (slug/ft^3).
%
% References:
% MIT Unified Propulsion 7 (Actuator Disk Theory)
% https://ocw.mit.edu/ans7870/16/16.unified/propulsionS04/UnifiedPropulsion7/
% NASA Glenn: https://www1.grc.nasa.gov/beginners-guide-to-aeronautics/propeller-thrust/

root = fileparts(mfilename('fullpath'));
if nargin < 1
    output_dir = fullfile(root, 'results', 'propeller_candidate_6ft');
end

nprops = 6;
blades_per_prop = 3; %#ok<NASGU> The disk equation does not use blade count.
D_ft = 6.0;
rpm = 1900.0;
shaft_hp_each = 150.0;
rho = 0.00237689;          % ISA MSL, slug/ft^3
knot_to_ft_s = 1.687809857;
ft_lbf_per_shp_s = 550.0;
A_ft2_each = pi * (D_ft/2)^2;
n_rev_s = rpm/60;
P_shaft_each_ft_lbf_s = shaft_hp_each * ft_lbf_per_shp_s;
P_shaft_total_ft_lbf_s = nprops * P_shaft_each_ft_lbf_s;

% These are hypothetical wake-power fractions, not measurements.
transfer_cases = [0.70, 0.80, 0.90, 1.00];
velocity_kt = (0:2:100)';
velocity_ft_s = velocity_kt * knot_to_ft_s;

T_lbf = zeros(numel(velocity_kt), numel(transfer_cases));
eta_prop = zeros(size(T_lbf));
vi_ft_s = zeros(size(T_lbf));
for j = 1:numel(transfer_cases)
    wake_power_each = transfer_cases(j) * P_shaft_each_ft_lbf_s;
    for k = 1:numel(velocity_kt)
        V = velocity_ft_s(k);
        % Positive unique vi, solved by bisection. Finite even at V=0.
        lo = 0;
        hi = (wake_power_each/(2*rho*A_ft2_each))^(1/3);
        for iter = 1:80
            mid = (lo + hi)/2;
            power_calc = 2*rho*A_ft2_each*mid*(V+mid)^2;
            if power_calc < wake_power_each
                lo = mid;
            else
                hi = mid;
            end
        end
        vi = (lo + hi)/2;
        thrust_each = 2*rho*A_ft2_each*vi*(V+vi);
        T_lbf(k,j) = nprops * thrust_each;
        vi_ft_s(k,j) = vi;
        eta_prop(k,j) = T_lbf(k,j) * V / P_shaft_total_ft_lbf_s;
        assert(abs(thrust_each*(V+vi)-wake_power_each) ...
            / wake_power_each < 1e-10, 'Wake-power closure failed');
    end
end

angular_speed_rad_s = 2*pi*n_rev_s;
torque_each_ft_lbf = P_shaft_each_ft_lbf_s/angular_speed_rad_s;
Cp_required = P_shaft_each_ft_lbf_s/(rho*n_rev_s^3*D_ft^5);
tip_speed_ft_s = pi * D_ft * n_rev_s;
J = velocity_ft_s/(n_rev_s*D_ft);

out = struct();
out.assumptions = struct('n_propellers',nprops, ...
    'blades_per_propeller',3,'diameter_ft',D_ft, ...
    'rpm',rpm,'power_shp_each',shaft_hp_each, ...
    'total_shaft_hp',nprops*shaft_hp_each, ...
    'density_slug_ft3',rho, ...
    'power_transfer_fractions',transfer_cases);
out.disk_area_ft2_total = nprops*A_ft2_each;
out.tip_speed_ft_s = tip_speed_ft_s;
out.required_torque_ft_lbf_each = torque_each_ft_lbf;
out.required_power_coefficient_Cp = Cp_required;
out.static_ideal_upper_bound_lbf = T_lbf(1,4);
out.thrust_lbf = T_lbf;
out.propulsive_efficiency = eta_prop;
out.induced_velocity_ft_s = vi_ft_s;
out.speed_kt = velocity_kt;
out.advance_ratio = J;
out.data = table(velocity_kt, J, T_lbf(:,1), T_lbf(:,2), ...
    T_lbf(:,3), T_lbf(:,4), eta_prop(:,1), eta_prop(:,2), ...
    eta_prop(:,3), eta_prop(:,4), 'VariableNames', { ...
    'airspeed_kt','advance_ratio_J','thrust_case70_lbf', ...
    'thrust_case80_lbf','thrust_case90_lbf', ...
    'thrust_ideal_upper_bound_lbf','eta_case70', 'eta_case80', ...
    'eta_case90','eta_ideal'});
out.warning = ['CONDITIONAL ACTUATOR-DISK ESTIMATES ONLY. ' ...
  'No three-blade propeller coefficients, blade twist/chord/pitch, ' ...
  'RPM-versus-torque validation, installed interference, ' ...
  'or complete water-resistance curve. NOT a takeoff-distance verification.'];

figure_handle = figure('Color','w', 'Name','Concept 4 Conditional Thrust');
plot(velocity_kt, T_lbf(:,1), '-', 'LineWidth',1.7); hold on;
plot(velocity_kt, T_lbf(:,2), '-', 'LineWidth',1.7);
plot(velocity_kt, T_lbf(:,3), '-', 'LineWidth',1.7);
plot(velocity_kt, T_lbf(:,4), '--', 'LineWidth',1.7);
grid on;
xlabel('Airspeed (knots)'); ylabel('Total thrust (lbf)');
title('Concept 4: six 6-ft propellers, 1900 rpm, 900 shp');
legend({'70% wake-power case','80% wake-power case', ...
    '90% wake-power case','Ideal actuator-disk upper bound'}, ...
    'Location','northeast');
out.figure = figure_handle;

fprintf('6 x 3-blade propellers, D=6 ft, RPM=1900, shaft power=900 shp\n');
fprintf('Total disk area = %.1f ft^2; tip speed = %.1f ft/s\n', ...
    out.disk_area_ft2_total, tip_speed_ft_s);
fprintf('Torque per prop = %.1f ft-lbf; Cp required = %.4f\n', ...
    torque_each_ft_lbf, Cp_required);
fprintf('Ideal static upper bound = %.0f lbf total\n',T_lbf(1,4));
for v_test = [0 40 80 92]
    idx = find(velocity_kt == v_test, 1);
    fprintf('%3g kt: thrust 70/80/90/ideal = %.0f / %.0f / %.0f / %.0f lbf\n', ...
        v_test,T_lbf(idx,1),T_lbf(idx,2),T_lbf(idx,3),T_lbf(idx,4));
end
fprintf('%s\n',out.warning);

if ~isempty(output_dir)
    if ~isfolder(output_dir), mkdir(output_dir); end
    writetable(out.data, fullfile(output_dir,'propeller_thrust_conditional.csv'));
    exportgraphics(figure_handle, ...
        fullfile(output_dir,'propeller_thrust_conditional.png'), ...
        'Resolution',220);
end
end
