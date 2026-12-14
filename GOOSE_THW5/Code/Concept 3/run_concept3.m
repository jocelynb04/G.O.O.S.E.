function result = run_concept3()
%RUN_CONCEPT3 Evaluate constraints and return fixed-hardware mission diagnostics.
% Mission feasibility failures remain in result.mission.feasible and reasons.
here = fileparts(mfilename('fullpath'));
addpath(here,fullfile(here,'framework'),'-begin');
result.constraints = matchingdiagram();
% Report Figure 10 overlays: comparison aircraft, Viceroy, and 10% W/P margin.
ax = gca; hold(ax,'on');
ref = findobj(ax,'DisplayName','Caravan reference');
set(ref,'DisplayName','Conventional Caravan EX Amphibian');
plot(ax,8845.016976807/279,8845.016976807/1374.2,'rs', ...
    'MarkerSize',8,'DisplayName','Twin AMP-H570 Caravan');
xline(ax,54,'b-','DisplayName','Regent Viceroy wing loading');
result.design_point = struct('wing_loading_psf',result.constraints.WS_best, ...
    'power_loading_lb_per_hp',0.9*result.constraints.WP_best);
plot(ax,result.design_point.wing_loading_psf,result.design_point.power_loading_lb_per_hp, ...
    'bd','MarkerFaceColor','b','DisplayName','Design point');
legend(ax,'Location','northeast'); hold(ax,'off');
obj = ttpa_disciplines();
result.mission = concept3_mission_energy(obj.sizing.W_TO_guess_lbf,obj,CheckLimits=false);
end
