function out = run_concept4_constraint_diagram_style(reference, output_dir)
root = fileparts(mfilename('fullpath'));
if nargin < 1, reference = []; end
if nargin < 2, output_dir = fullfile(root,'results','reference_208b'); end
out = run_concept4_constraints_12500(reference,output_dir);
T = out.data;
fig = figure('Name','Concept 4 fixed-wing capability','Visible','off','Color','w');
cleanup = onCleanup(@() close(fig));
layout = tiledlayout(fig,2,1);
conditions = ["climb_sea_level","climb_10000ft","cruise_180ktas"];
labels = {'2,000 fpm at sea level','500 fpm at 10,000 ft','180 KTAS at 10,000 ft'};
ax = nexttile(layout);
hold(ax,'on');
for k = 1:numel(conditions)
    rows = T(T.condition==conditions(k),:);
    plot(ax,rows.wing_loading_psf,rows.required_motor_shaft_hp,'DisplayName',labels{k});
end
yline(ax,T.available_motor_shaft_hp(1),'k--','DisplayName','Continuous installed motor power');
xlabel(ax,'Wing loading (lb/ft^2)');
ylabel(ax,'Motor shaft power (hp)');
grid(ax,'on');
legend(ax,'Location','best');
ax = nexttile(layout);
hold(ax,'on');
cruise = T(T.condition=="cruise_180ktas",:);
plot(ax,cruise.wing_loading_psf,cruise.required_motor_bus_kw,'DisplayName','180 KTAS motor bus demand');
plot(ax,cruise.wing_loading_psf,cruise.available_generator_bus_kw,'--','DisplayName','Generator DC bus limit');
plot(ax,cruise.wing_loading_psf,cruise.required_battery_bus_kw,'DisplayName','180 KTAS battery shortfall');
if all(isfinite(cruise.available_battery_bus_kw))
    yline(ax,cruise.available_battery_bus_kw(1),'k:','DisplayName','Installed battery discharge limit');
end
xline(ax,out.landing_stall_screen_W_by_S_psf,':','DisplayName','Provisional landing stall boundary');
xline(ax,out.team_target_weight_lb/T.wing_area_ft2(1),'--','DisplayName','Team target');
reference_label = 'Reference evaluation weight';
if out.reference_weight_converged, reference_label = 'Reference closure weight'; end
xline(ax,out.reference_weight_lb/T.wing_area_ft2(1),'-','DisplayName',reference_label);
xlabel(ax,'Wing loading (lb/ft^2)');
ylabel(ax,'Electrical power (kW)');
grid(ax,'on');
legend(ax,'Location','best');
title(layout,'Concept 4 fixed 279-ft^2 wing capability screen');
if ~isempty(output_dir)
    exportgraphics(fig,fullfile(output_dir,'reference_constraint_diagram.png'),'Resolution',250);
    savefig(fig,fullfile(output_dir,'reference_constraint_diagram.fig'));
end
end
