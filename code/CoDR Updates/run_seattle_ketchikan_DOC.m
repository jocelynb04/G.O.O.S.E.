%% Seattle-Ketchikan preliminary DOC and revenue sensitivity
% Run from the Goose repository root, after normal repository setup.
% Does not modify mission JSON or aircraft design files.
clearvars; clc;

%% Inputs
route_nm = 590;
seats = 9;
TOGW_lb = 12490;
fare = 400;
load_factor = 0.75;
fuel_price = 8.65;
fuel_density = 6.8;
maintenance_rate = 150;
pilot_rate = 62.92 * 1.25;
% Equivalent hourly rates reconstructed from prior DOC output.
insurance_rate = 15;
depreciation_rate = 85;
financing_rate = 30;
other_rate = 10;
fees = 150;
use_saved_mission = false; % true reproduces prior rounded mission inputs

%% Mission
if use_saved_mission
    fuel_lb = 1146.3;
    elapsed_min = 276.4;
    feasible = false;
else
    assert(isfile('concept3.json'), 'Run from repository root containing concept3.json.');
    obj = ttpa_disciplines();
    obj.miss = MissionProfileReader.read_profile(fullfile(pwd,'concept3.json'),'normal_mission');
    idx = find(strcmp({obj.miss.segments.type},'cruise'));
    assert(isscalar(idx), 'Expected exactly one cruise segment.');
    obj.miss.segments(idx).distance_nm = route_nm;
    r = concept3_mission_energy(TOGW_lb,obj,CheckLimits=false);
    fuel_lb = r.fuel_lb;
    elapsed_min = r.elapsed_min;
    feasible = logical(r.feasible);
end
assert(isscalar(fuel_lb) && isfinite(fuel_lb) && fuel_lb >= 0);
assert(isscalar(elapsed_min) && isfinite(elapsed_min) && elapsed_min > 0);
assert(isscalar(feasible));
block_hr = elapsed_min / 60;
fuel_gal = fuel_lb / fuel_density;
seat_nm = seats * route_nm;

%% Baseline and crew sensitivity
pilots = [2;1];
components = [repmat(fuel_gal*fuel_price,2,1), ...
    pilots*pilot_rate*block_hr, ...
    repmat(block_hr*[maintenance_rate insurance_rate depreciation_rate financing_rate],2,1), ...
    repmat([fees other_rate*block_hr],2,1)];
doc = sum(components,2);
revenue = repmat(seats*load_factor*fare,2,1);
summary = table(pilots,doc,doc/seat_nm,revenue,revenue/seat_nm,revenue-doc, ...
    doc/(seats*fare),doc/(seats*load_factor),repmat(feasible,2,1), ...
    'VariableNames',{'Pilots','DOC_USD','DOC_per_available_seat_nmi', ...
    'Revenue_USD','Revenue_per_available_seat_nmi','Margin_USD', ...
    'BreakEvenLoad','BreakEvenFare_USD','MissionFeasible'});
costs = array2table([pilots components], 'VariableNames', ...
    {'Pilots','Fuel','Crew','Maintenance','Insurance','Depreciation', ...
    'Financing','Fees','OilOther'});

fprintf('Seattle-Ketchikan | %.0f nmi | %d seats | %.0f%% load | $%.2f fare\n',route_nm,seats,100*load_factor,fare);
fprintf('Fuel: %.3f lb (%.3f gal) | Elapsed: %.3f min\n',fuel_lb,fuel_gal,elapsed_min);
if ~feasible
    warning('Flight model not power-feasible; costs are a sensitivity case.');
end
disp(costs); disp(summary);

%% Fare and occupancy sensitivity (fixed mission cost)
[P,F,L] = ndgrid(pilots,350:50:650,[0.50 0.60 0.75 0.85 0.90 1.00]);
D = zeros(size(P));
for k = 1:numel(pilots)
    D(P==pilots(k)) = doc(k);
end
R = seats.*F.*L;
sensitivity = table(P(:),F(:),L(:),D(:),R(:),R(:)-D(:), ...
    repmat(feasible,numel(P),1), 'VariableNames', ...
    {'Pilots','Fare_USD','LoadFactor','DOC_USD','Revenue_USD','Margin_USD','MissionFeasible'});

%% Export results to a separate timestamped directory
outdir = fullfile(pwd,'DOC_results',char(datetime('now','Format','yyyyMMdd_HHmmss_SSS')));
mkdir(outdir);
writetable(summary,fullfile(outdir,'summary.csv'));
writetable(costs,fullfile(outdir,'cost_components.csv'));
writetable(sensitivity,fullfile(outdir,'fare_load_sensitivity.csv'));
inputs = table(route_nm,seats,TOGW_lb,fare,load_factor,fuel_price,fuel_density, ...
    maintenance_rate,pilot_rate,insurance_rate,depreciation_rate,financing_rate, ...
    other_rate,fees,fuel_lb,elapsed_min,feasible,use_saved_mission);
writetable(inputs,fullfile(outdir,'inputs.csv'));
fprintf('Results saved in: %s\n',outdir);
