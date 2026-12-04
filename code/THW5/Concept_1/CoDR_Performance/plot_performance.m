function files = plot_performance(resultsDir, outputDir)
%PLOT_PERFORMANCE Export the three THW5 CoDR figures from analysis CSVs.
%   Run analyze_performance first, then:
%       files = plot_performance;
%   To plot either MATLAB or Python CSVs from another folder:
%       files = plot_performance("C:/path/to/results", "C:/path/to/plots");

arguments
    resultsDir (1,1) string = ""
    outputDir (1,1) string = ""
end
if resultsDir == ""
    resultsDir = fullfile(fileparts(mfilename('fullpath')), "results_matlab");
end
if outputDir == ""
    outputDir = resultsDir;
end
assert(isfolder(resultsDir), 'Run analyze_performance first or pass an existing results folder.');
if ~isfolder(outputDir)
    mkdir(outputDir);
end

palette = struct('teal', [20 102 106]/255, 'rust', [172 70 43]/255, ...
    'dark', [23 42 54]/255, 'slate', [76 100 115]/255, 'reserve', [185 210 209]/255);
files = fullfile(outputDir, ["matched_mission_fuel.png"; "cruise_thrust.png"; "concept1_fuel_trade.png"]);
plotMatched(resultsDir, files(1), palette);
plotCruise(resultsDir, files(2), palette);
plotTrade(resultsDir, files(3), palette);
fprintf('Three CoDR figures saved to %s\n', outputDir);
end

function plotMatched(folder, path, p)
missions = loadResults(folder, "mission_comparison.csv");
missions = missions(missions.Case == "Matched regional leg", :);
assert(height(missions) == 2, 'Expected the two aircraft rows for the matched regional leg.');
proxy = loadResults(folder, "caravan_ground_fuel_sensitivity.csv");

fig = newFigure([1300 600]);
cleanup = onCleanup(@() close(fig));
layout = tiledlayout(fig, 1, 2, 'Padding', 'loose', 'TileSpacing', 'loose');
styleTitle(layout, "Fuel on the same 300 nmi mission", ...
    "150 KTAS at 10,000 ft ISA   |   800 lb including crew   |   45 min IFR loiter", p);

ax = nexttile(layout);
fuel = [missions.First_landing_trip_fuel_lb, missions.Dispatch_minus_trip_fuel_lb];
bars = bar(ax, 1:2, fuel, 0.56, 'stacked', 'EdgeColor', 'none');
bars(1).FaceColor = p.teal;
bars(2).FaceColor = p.reserve;
xticks(ax, 1:2);
xticklabels(ax, ["Concept 1", "Cessna 208B EX Amphibian"]);
xlim(ax, [0.4 2.6]);
ylim(ax, [0 1230]);
ylabel(ax, 'Fuel (lb)');
title(ax, 'Modeled fuel by aircraft');
for i = 1:height(missions)
    total = missions.Dispatch_fuel_lb(i);
    text(ax, i, total + 28, compose("%.0f lb", total), 'HorizontalAlignment', 'center', ...
        'FontWeight', 'bold', 'Color', p.dark);
end
legend(ax, bars, ["Fuel through first landing", "Additional dispatch fuel"], ...
    'Location', 'southoutside', 'Box', 'off');
styleAxes(ax, p);

ax = nexttile(layout);
hold(ax, 'on');
caravan = plot(ax, proxy.Caravan_ground_proxy_pct, proxy.Caravan_dispatch_fuel_lb, '-o', ...
    'LineWidth', 2, 'Color', p.rust, 'MarkerFaceColor', p.rust);
concept = yline(ax, proxy.Concept_1_dispatch_fuel_lb(1), '--', 'LineWidth', 2, 'Color', p.teal);
xlim(ax, [-5 105]);
ylim(ax, [820 1090]);
xticks(ax, proxy.Caravan_ground_proxy_pct);
xlabel(ax, 'Share of inherited Caravan ground-fuel proxy (%)');
ylabel(ax, 'Dispatch fuel (lb)');
title(ax, 'Sensitivity to Caravan ground fuel');
legend(ax, [caravan, concept], ["Cessna 208B EX Amphibian", "Concept 1"], ...
    'Location', 'northwest', 'Box', 'off');
styleAxes(ax, p);
exportgraphics(layout, path, 'Resolution', 180, 'BackgroundColor', 'white');
end

function plotCruise(folder, path, p)
curves = loadResults(folder, "cruise_curves.csv");
concept = curves(curves.Aircraft == "Concept 1", :);
caravan = curves(curves.Aircraft == "Cessna 208B EX Amphibian", :);

fig = newFigure([1100 620]);
cleanup = onCleanup(@() close(fig));
layout = tiledlayout(fig, 1, 1, 'Padding', 'loose');
styleTitle(layout, "Cruise thrust at 10,000 ft ISA", ...
    "Clean configuration at each aircraft's design weight   |   Shaft power excludes charging", p);
ax = nexttile(layout);
hold(ax, 'on');
conceptRequired = plot(ax, concept.KTAS, concept.Thrust_required_lbf, 'Color', p.teal, 'LineWidth', 2.4);
conceptAvailable = plot(ax, concept.KTAS, concept.Thrust_available_lbf, '--', 'Color', p.teal, 'LineWidth', 2.1);
caravanRequired = plot(ax, caravan.KTAS, caravan.Thrust_required_lbf, 'Color', p.rust, 'LineWidth', 2.4);
caravanAvailable = plot(ax, caravan.KTAS, caravan.Thrust_available_lbf, '--', 'Color', p.rust, 'LineWidth', 2.1);
xline(ax, 164, 'Color', p.rust, 'Alpha', 0.45);
xline(ax, 180, 'Color', p.teal, 'Alpha', 0.45);
text(ax, 164, 3870, ["164 KTAS"; "Caravan published max"], ...
    'HorizontalAlignment', 'center', 'Color', p.rust);
text(ax, 180, 3870, ["180 KTAS"; "Concept 1 requirement"], ...
    'HorizontalAlignment', 'center', 'Color', p.teal);
xlim(ax, [115 210]);
ylim(ax, [500 4200]);
xlabel(ax, 'True airspeed (KTAS)');
ylabel(ax, 'Thrust (lbf)');
legend(ax, [conceptRequired, conceptAvailable, caravanRequired, caravanAvailable], ...
    ["Concept 1 required","Concept 1 available","Cessna 208B EX Amphibian required", ...
    "Cessna 208B EX Amphibian available"], 'Location', 'southoutside', 'Box', 'off', 'NumColumns', 2);
styleAxes(ax, p);
exportgraphics(layout, path, 'Resolution', 180, 'BackgroundColor', 'white');
end

function plotTrade(folder, path, p)
data = loadResults(folder, "fuel_sensitivity.csv");
baseline = data.Dispatch_fuel_lb(data.Variable == "Baseline");
cases = data(data.Variable ~= "Baseline", :);
change = cases.Delta_fuel_lb;
margin = cases.Weight_buildup_margin_lb;
index = (1:height(cases))';

fig = newFigure([1070 630]);
cleanup = onCleanup(@() close(fig));
layout = tiledlayout(fig, 1, 1, 'Padding', 'loose');
styleTitle(layout, "Which assumptions move Concept 1 fuel burn?", ...
    compose("869 nmi and 2,430 lb payload   |   Baseline dispatch fuel %.0f lb", baseline), p);
ax = nexttile(layout);
hold(ax, 'on');
bars = barh(ax, index, change, 0.56, 'FaceColor', 'flat', 'EdgeColor', 'none');
colors = repmat(p.teal, height(cases), 1);
colors(change > 0, :) = repmat(p.rust, nnz(change > 0), 1);
bars.CData = colors;
xline(ax, 0, 'Color', p.dark);
yticks(ax, index);
yticklabels(ax, cases.Variable);
ax.YDir = 'reverse';
xlim(ax, [-580 545]);
ylim(ax, [0.4 height(cases)+0.6]);
xlabel(ax, 'Change in dispatch fuel (lb)');
for i = 1:numel(change)
    offset = 13;
    alignment = 'left';
    if change(i) < 0
        offset = -offset;
        alignment = 'right';
    end
    text(ax, change(i) + offset, i, compose("%+.0f lb", change(i)), ...
        'HorizontalAlignment', alignment, 'Color', p.dark, 'FontSize', 10);
    if margin(i) < 0
        text(ax, change(i)/2, i, compose("%.0f lb over design weight", abs(margin(i))), ...
            'HorizontalAlignment', 'center', 'Color', 'white', 'FontWeight', 'bold', 'FontSize', 9);
    end
end
styleAxes(ax, p);
ax.XGrid = 'on';
ax.YGrid = 'off';
exportgraphics(layout, path, 'Resolution', 180, 'BackgroundColor', 'white');
end

function data = loadResults(folder, filename)
path = fullfile(folder, filename);
assert(isfile(path), 'Missing %s. Run analyze_performance or provide the Python results folder.', path);
data = readtable(path, 'TextType', 'string');
end

function fig = newFigure(dimensions)
fig = figure('Visible', 'off', 'Color', 'white', 'Units', 'pixels', ...
    'Position', [80 80 dimensions], 'DefaultAxesFontName', 'Arial', 'DefaultAxesFontSize', 11);
end

function styleTitle(layout, heading, details, p)
title(layout, heading, 'FontSize', 21, 'FontWeight', 'bold', 'Color', p.dark);
subtitle(layout, details, 'FontSize', 11, 'Color', p.slate);
end

function styleAxes(ax, p)
ax.Box = 'off';
ax.YGrid = 'on';
ax.GridAlpha = 0.18;
ax.XColor = p.slate;
ax.YColor = p.slate;
ax.TickLength = [0 0];
ax.TickLabelInterpreter = 'none';
end
