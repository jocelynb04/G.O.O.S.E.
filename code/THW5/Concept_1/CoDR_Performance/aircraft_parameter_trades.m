function study = aircraft_parameter_trades(outputDir, conceptDir)
%AIRCRAFT_PARAMETER_TRADES Plot the CoDR sizing trades for revised Concept 1.
%   Save in THW5/Concept_1/CoDR_Performance, then run:
%       study = aircraft_parameter_trades;
%   The inputs are the existing Jason_Edits sizing outputs and the
%   results_matlab/early_return_assist.csv produced by analyze_performance.
%   Optional arguments choose the output directory and THW5/Concept_1 folder.
%   PNGs are saved in results_parameters by default.

arguments
    outputDir (1,1) string = ""
    conceptDir (1,1) string = ""
end
here = string(fileparts(mfilename('fullpath')));
if conceptDir == ""
    conceptDir = string(fileparts(here));
end
if outputDir == ""
    outputDir = fullfile(here, "results_parameters");
end

archive = fullfile(conceptDir, "Jason_Edits", "results");
missionResults = fullfile(conceptDir, "CoDR_Performance", "results_matlab");
point = loadTable(archive, "OpenVSP_design_point.csv");
curves = loadTable(archive, "OpenVSP_constraint_curves.csv");
sweep = loadTable(archive, "OpenVSP_feasibility_trade.csv");
power = loadTable(archive, "OpenVSP_power_checks.csv");
assist = loadTable(missionResults, "early_return_assist.csv");
assert(height(point) == 1, 'Expected a single current Concept 1 design point.');

% Compare only the rows at the same design weight with the enlarged tails.
% At fixed wing loading, this subset also holds wing area constant.
trade = sweep(abs(sweep.DesignWeight_lbf - point.DesignWeight_lbf) < 1e-6 ...
    & sweep.TailAreaFactor == 2, :);
target = sortrows(trade(trade.Pack_Wh_kg == 300 & trade.Discharge_C == 8, :), 'Span_ft');
alternate = sortrows(trade(trade.Pack_Wh_kg == 250 & trade.Discharge_C == 6, :), 'Span_ft');
assert(height(target) == 2 && height(alternate) == 2 && isequal(target.Span_ft, alternate.Span_ft), ...
    'Expected two spans for both pack assumptions at the selected weight.');
assert(all(abs(trade.WingArea_ft2 - point.WingArea_ft2) < 1e-6), ...
    'The selected trade rows must hold wing area constant.');

water = power(startsWith(power.Requirement, "Water takeoff"), :);
climb = power(startsWith(power.Requirement, "ROC 2000"), :);
ready = assist(assist.Assist_delay_s == 0, :);
delayed = assist(assist.Assist_delay_s == 10, :);
assert(height(water) == 1 && height(climb) == 1 && height(ready) == 1 && height(delayed) == 1, ...
    'The water takeoff, climb and assist inputs must each identify a single case.');
assert(abs(ready.Installed_motor_rating_shp - water.AvailableRatedShaft_hp) < 1e-6 ...
    && abs(delayed.Installed_motor_rating_shp - water.AvailableRatedShaft_hp) < 1e-6, ...
    'The assist results and the power checks must use the same installed electric rating.');

if ~isfolder(outputDir)
    mkdir(outputDir);
end
files = fullfile(outputDir, ["wing_power_sizing.png"; "span_and_battery_trade.png"; "hybrid_power_sizing.png"]);
colors = struct('teal',[20 102 106]/255, 'pale',[214 232 230]/255, ...
    'rust',[172 70 43]/255, 'gray',[120 142 155]/255, 'dark',[23 42 54]/255);
plotSizing(point, curves, files(1), colors);
plotSpanBattery(point, target, alternate, files(2), colors);
plotHybridPower(water, climb, ready, delayed, files(3), colors);

study = struct('design_point', point, 'span_and_pack_sweep', trade, ...
    'assist_cases', [ready; delayed], 'figures', files);
fprintf('Aircraft parameter figures saved to %s\n', outputDir);
end

function plotSizing(point, curves, path, p)
ws = point.WingLoading_lbf_ft2;
wp = point.TurbinePowerLoading_lbf_hp;
low = point.SpanMinimumWingLoading;
high = point.LandingMaximumWingLoading;
x = curves.WingLoading_lbf_ft2;
envelope = curves.Envelope_lbf_hp;
band = x >= low - 1e-9 & x <= high + 1e-9;
assert(low < ws && ws < high && wp < interp1(x, envelope, ws), ...
    'The selected point falls outside the modeled feasible region.');
assert(all(abs(envelope(band) - curves.WaterTakeoff_50FtObstacleIn2000Ft(band)) < 1e-8), ...
    'Check which constraint governs before plotting the sizing envelope.');

fig = newFigure([1180 665]);
cleanup = onCleanup(@() close(fig));
layout = tiledlayout(fig, 1, 1, 'Padding','loose');
title(layout, 'Span and water landing bound the wing size', 'FontSize', 20);
subtitle(layout, 'Fixed design weight, aspect ratio and electric-to-turbine power ratio');
ax = nexttile(layout);
hold(ax,'on');
patch(ax, [x(band); flipud(x(band))], ...
    [envelope(band); repmat(7.65,nnz(band),1)], p.pale, 'EdgeColor','none');
plot(ax, x, curves.ROC2000Ft_minAtMSL, '--', 'Color',p.gray, 'LineWidth',1.6);
plot(ax, x, envelope, 'Color',p.teal, 'LineWidth',2.4);
xline(ax,low,'--','Color',p.gray);
xline(ax,high,'--','Color',p.rust);
text(ax,low-0.035,10.63,{'65 ft span limit';sprintf('%.2f lb/ft^2',low)}, ...
    'HorizontalAlignment','right','VerticalAlignment','top','Color',p.gray);
text(ax,high+0.035,10.63,{'Water landing limit';sprintf('%.2f lb/ft^2',high)}, ...
    'VerticalAlignment','top','Color',p.rust);
text(ax,18.0,10.32,'Sea-level climb limit','HorizontalAlignment','center','Color',p.gray);
text(ax,18.0,9.18,'Electric water takeoff limits power loading', ...
    'HorizontalAlignment','center','Color',p.teal);
plot(ax,ws,wp,'o','MarkerFaceColor',p.dark,'MarkerEdgeColor','white','MarkerSize',9);
text(ax,ws+0.15,wp,{'Selected Concept 1';sprintf('%.2f lb/ft^2  |  %.2f lb/shp',ws,wp)}, ...
    'FontWeight','bold','Color',p.dark);
text(ax,high-0.05,7.84,'Modeled feasible region','Color',p.teal, ...
    'HorizontalAlignment','right','FontWeight','bold');
xlim(ax,[16.25 19.70]);
ylim(ax,[7.65 10.75]);
xlabel(ax,'Wing loading W/S (lb/ft^2)');
ylabel(ax,'Weight / rated turbine power W/P (lb/shp)');
styleAxes(ax,'y');
exportgraphics(layout,path,'Resolution',180,'BackgroundColor','white');
end

function plotSpanBattery(point, target, alternate, path, p)
fig = newFigure([1270 645]);
cleanup = onCleanup(@() close(fig));
layout = tiledlayout(fig,1,2,'Padding','loose','TileSpacing','loose');
title(layout,'The longer wing lowers electric power demand','FontSize',20);
subtitle(layout,sprintf('THW5 sizing trade at %.1f ft^2 and %.0f lb with the same tail sizes', ...
    point.WingArea_ft2, point.DesignWeight_lbf));
x = 1:height(target);
spanLabels = compose("%.1f ft",target.Span_ft);
ax = nexttile(layout);
hold(ax,'on');
electric = target.ElectricRating_hp;
plot(ax,x,electric,'-o','Color',p.teal,'LineWidth',2.2,'MarkerFaceColor',p.teal);
for i = x
    text(ax,i,electric(i)+3,compose("%.0f shp",electric(i)), ...
        'HorizontalAlignment','center','FontWeight','bold');
end
text(ax,1.53,584,compose("%.0f shp",electric(2)-electric(1)), ...
    'HorizontalAlignment','center','Color',p.teal,'FontWeight','bold');
xticks(ax,x);
xticklabels(ax,compose("%.1f ft | AR %.2f",target.Span_ft,target.AspectRatio));
xlim(ax,[0.6 2.4]);
ylim(ax,[550 610]);
ylabel(ax,'Required electric rating (shp)');
title(ax,'Span and aspect ratio trade');
styleAxes(ax,'y');

ax = nexttile(layout);
hold(ax,'on');
weightMargin = [target.WeightMargin_lbf,alternate.WeightMargin_lbf];
bars = bar(ax,x,weightMargin,0.65,'grouped','EdgeColor','none');
bars(1).FaceColor = p.teal;
bars(2).FaceColor = p.rust;
for group = 1:numel(bars)
    for i = x
        value = weightMargin(i,group);
        direction = 1 - 2*(value < 0);
        text(ax,bars(group).XEndPoints(i),value + 15*direction,compose("%+.0f lb",value), ...
            'HorizontalAlignment','center','Color',bars(group).FaceColor,'FontWeight','bold');
    end
end
yline(ax,0,'Color',p.gray);
xticks(ax,x);
xticklabels(ax,spanLabels);
ylim(ax,[-57 460]);
ylabel(ax,'Margin to 12,490 lb design weight (lb)');
title(ax,'Weight margin by battery assumption');
legend(ax,bars,["300 Wh/kg, 8C","250 Wh/kg, 6C"],'Location','northwest','Box','off');
styleAxes(ax,'y');
exportgraphics(layout,path,'Resolution',180,'BackgroundColor','white');
end

function plotHybridPower(water, climb, ready, delayed, path, p)
fig = newFigure([1290 640]);
cleanup = onCleanup(@() close(fig));
layout = tiledlayout(fig,1,2,'Padding','loose','TileSpacing','loose');
title(layout,'Electric motor sizing depends on assist timing','FontSize',20);
subtitle(layout,sprintf('Early return without recharge | 10 s delay calls for %.0f kW against %.0f kW installed', ...
    delayed.Peak_battery_demand_kw, delayed.Battery_discharge_limit_kw));
ax = nexttile(layout);
turbo = [climb.RequiredRatedShaft_hp;climb.AvailableRatedShaft_hp];
powerBars(ax,turbo,[p.gray;p.teal],["Sea-level climb minimum","Selected turbine rating"],[0 1740]);
title(ax,'Turbine sizing');

ax = nexttile(layout);
electric = [water.RequiredRatedShaft_hp;ready.Electric_demand_shp;delayed.Electric_demand_shp];
powerBars(ax,electric,[p.teal;p.teal;p.rust], ...
    ["Water takeoff minimum","Early return, immediate assist","Early return, 10 s assist delay"],[0 980]);
xline(ax,ready.Installed_motor_rating_shp,'--', ...
    compose("%.0f shp installed",ready.Installed_motor_rating_shp), ...
    'Color',p.dark,'LabelVerticalAlignment','top','LabelOrientation','horizontal');
title(ax,'Electric power demand');
exportgraphics(layout,path,'Resolution',180,'BackgroundColor','white');
end

function powerBars(ax, values, colors, labels, limits)
hold(ax,'on');
bars = barh(ax,1:numel(values),values,0.49,'FaceColor','flat','EdgeColor','none');
bars.CData = colors;
yticks(ax,1:numel(values));
yticklabels(ax,labels);
ax.YDir = 'reverse';
xlim(ax,limits);
ylim(ax,[0.45,numel(values)+0.55]);
for i = 1:numel(values)
    text(ax,values(i)-0.018*limits(2),i,compose("%.0f",values(i)), ...
        'HorizontalAlignment','right','Color','white','FontWeight','bold');
end
xlabel(ax,'Shaft power (shp)');
styleAxes(ax,'x');
end

function result = loadTable(folder, name)
path = fullfile(folder,name);
assert(isfile(path),'Missing input: %s',path);
result = readtable(path,'TextType','string');
end

function fig = newFigure(dimensions)
fig = figure('Visible','off','Color','white','Units','pixels', ...
    'Position',[60 60 dimensions],'DefaultAxesFontName','Arial','DefaultAxesFontSize',11);
end

function styleAxes(ax,direction)
ax.Box = 'off';
ax.Layer = 'top';
ax.XGrid = strcmp(direction,'x');
ax.YGrid = strcmp(direction,'y');
ax.GridAlpha = 0.17;
ax.TickLength = [0 0];
ax.TickLabelInterpreter = 'none';
end
