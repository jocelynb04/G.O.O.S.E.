function results = PSC_Seattle_Ketchikan_DOC(p)
% PSC_SEATTLE_KETCHIKAN_DOC  Preliminary route operating economics.
%
% Run:  results = PSC_Seattle_Ketchikan_DOC();
% Edit scenario inputs without changing the original Concept 3 files:
%       results = PSC_Seattle_Ketchikan_DOC(struct('fare_usd',400,'fuel_price_per_gal',9));
%
% The saved baseline mission is NOT power-feasible: the 1,334.7-lb fuel
% estimate and 333.1-min elapsed time are diagnostic, reserve-inclusive
% numbers from the preliminary Concept 3 mission model, not verified PSC
% performance. Replace these inputs after propulsion and mission updates.
%
% All non-fuel DOC inputs below are EXPLICIT SCENARIO ASSUMPTIONS, not
% supplier quotations, certified costs, or empirically fitted forecasts.
% Financing/depreciation rates are proxies pending aircraft unit pricing.

if nargin < 1 || isempty(p)
    p = struct();
end

% Market and mission baseline
p = set_default(p,'route_nm',590);
p = set_default(p,'seats',9);
p = set_default(p,'load_factor',0.75);
p = set_default(p,'fare_usd',350);
p = set_default(p,'fuel_price_per_gal',8.65);
p = set_default(p,'fuel_density_lb_per_gal',6.8);
p = set_default(p,'mission_fuel_lb',1334.7); % reserve-inclusive diagnostic
p = set_default(p,'modeled_elapsed_hr',333.1/60); % incl. reserve + modeled phases

% DOC scenario assumptions; replace with researched inputs when available.
p = set_default(p,'pilot_count',2);
p = set_default(p,'pilot_hourly_cost_usd',90); % per pilot, fully burdened
p = set_default(p,'maintenance_usd_per_hr',150);
p = set_default(p,'insurance_usd_per_hr',15);
p = set_default(p,'depreciation_usd_per_hr',85);
p = set_default(p,'financing_usd_per_hr',30);
p = set_default(p,'landing_navigation_dock_fees_usd',150); % per one-way flight
p = set_default(p,'oil_and_other_direct_usd_per_hr',10);

assert(p.route_nm>0 && p.seats>0 && p.seats==round(p.seats));
assert(p.load_factor>=0 && p.load_factor<=1);
assert(p.fare_usd>=0 && p.fuel_price_per_gal>=0);
assert(p.fuel_density_lb_per_gal>0 && p.mission_fuel_lb>=0);
assert(p.modeled_elapsed_hr>0);

% Fuel is carried in pounds but purchased in US gallons.
fuel_gal = p.mission_fuel_lb / p.fuel_density_lb_per_gal;
fuel_cost_usd = fuel_gal * p.fuel_price_per_gal;
crew_cost_usd = p.pilot_count*p.pilot_hourly_cost_usd*p.modeled_elapsed_hr;
maintenance_cost_usd = p.maintenance_usd_per_hr*p.modeled_elapsed_hr;
insurance_cost_usd = p.insurance_usd_per_hr*p.modeled_elapsed_hr;
depreciation_cost_usd = p.depreciation_usd_per_hr*p.modeled_elapsed_hr;
financing_cost_usd = p.financing_usd_per_hr*p.modeled_elapsed_hr;
oil_other_cost_usd = p.oil_and_other_direct_usd_per_hr*p.modeled_elapsed_hr;
fees_usd = p.landing_navigation_dock_fees_usd;

DOC_usd = fuel_cost_usd + crew_cost_usd + maintenance_cost_usd + ...
    insurance_cost_usd + depreciation_cost_usd + financing_cost_usd + ...
    oil_other_cost_usd + fees_usd;

expected_pax = p.seats*p.load_factor;
revenue_usd = expected_pax*p.fare_usd;
ASM_nmi = p.seats*p.route_nm;

results = struct();
results.inputs = p;
results.fuel_gal = fuel_gal;
results.fuel_cost_usd = fuel_cost_usd;
results.breakdown = table( ...
    ["Fuel";"Crew";"Maintenance";"Insurance";"Depreciation"; ...
     "Financing";"Landing/navigation/dock fees";"Oil/other direct"], ...
    [fuel_cost_usd; crew_cost_usd; maintenance_cost_usd; insurance_cost_usd; ...
     depreciation_cost_usd; financing_cost_usd; fees_usd; oil_other_cost_usd], ...
    'VariableNames', {'CostComponent','USDPerFlight'});
results.doc_usd_per_flight = DOC_usd;
results.expected_passengers_per_flight = expected_pax;
results.revenue_usd_per_flight = revenue_usd;
results.available_seat_nmi = ASM_nmi;
results.doc_per_available_seat_nmi = DOC_usd/ASM_nmi;
results.revenue_per_available_seat_nmi = revenue_usd/ASM_nmi;
results.fuel_per_available_seat_nmi = fuel_cost_usd/ASM_nmi;
results.scenario_operating_margin_usd = revenue_usd-DOC_usd;
results.break_even_load_factor = DOC_usd/(p.seats*p.fare_usd);
results.break_even_fare_at_load_factor = DOC_usd/max(expected_pax,eps);
results.model_feasibility_established = false;
results.note = ['ILLUSTRATIVE preliminary cost scenario: reserve-inclusive ', ...
    'mission numbers from an infeasible propulsion configuration; ', ...
    'DOC non-fuel rates are assumptions, not observed costs. ', ...
    'Aircraft unit pricing and actual route block time must be validated.'];

fprintf('\nSeattle–Ketchikan preliminary DOC + revenue scenario\n');
fprintf('Route: %.0f nmi | Seats: %.0f | Load factor: %.0f%% | Fare: $%.2f\n', ...
    p.route_nm,p.seats,100*p.load_factor,p.fare_usd);
fprintf('Jet-A: $%.2f/gal | Fuel: %.1f lb = %.1f gal\n', ...
    p.fuel_price_per_gal,p.mission_fuel_lb,fuel_gal);
disp(results.breakdown);
fprintf('Fuel only: $%.2f/flight ($%.3f/available seat-nmi)\n', ...
    fuel_cost_usd,results.fuel_per_available_seat_nmi);
fprintf('Illustrative DOC: $%.2f/flight ($%.3f/available seat-nmi)\n', ...
    DOC_usd,results.doc_per_available_seat_nmi);
fprintf('Expected revenue: $%.2f/flight ($%.3f/available seat-nmi)\n', ...
    revenue_usd,results.revenue_per_available_seat_nmi);
fprintf('Illustrative operating margin: $%.2f/flight\n', ...
    results.scenario_operating_margin_usd);
fprintf('Break-even load: %.1f%% | Break-even fare at %.0f%% load: $%.2f\n', ...
    100*results.break_even_load_factor,100*p.load_factor, ...
    results.break_even_fare_at_load_factor);
fprintf('WARNING: Flight model not power-feasible; costs are a sensitivity case.\n\n');
end

function p = set_default(p, field, value)
    if ~isfield(p,field) || isempty(p.(field))
        p.(field) = value;
    end
end
