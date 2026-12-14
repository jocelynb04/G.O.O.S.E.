
%% ANSER - Modified GA DAPCA IV Cost Analysis
% Team 4 G.O.O.S.E.
% AOE 4065 - Air Vehicle Design
% Madeline Powell
%
% Method:
% Eastlake modified DAPCA IV, presented by Gudmundsson
% General Aviation Aircraft Design, Chapter 2 (2014).
%
% Extended to include series hybrid-electric propulsion.
% All final costs expressed approximately in 2025 USD.
%
% Preliminary conceptual design analysis.

clear;
clc;
close all;

%% 1. Aircraft Specifications

MTOW = 12126;                % lb
Payload = 2430;              % lb, including crew
MissionFuel = 1993;          % lb

OEW = MTOW - Payload - MissionFuel;

StructuralFraction = 0.65;
W_airframe = StructuralFraction * OEW; % lb

V_max = 180;                 % KTAS, design target
N_passengers = 9;
N_crew = 2;

%% 2. Production Assumptions

N = 345;                     % Aircraft produced
ProductionYears = 5;
AnnualProduction = N / ProductionYears;
Q_month = N / (12 * ProductionYears);

N_prototypes = 4;

ProfitMargin = 0.115;        % Selling-price margin proxy

%% 3. Aircraft Configuration Factors

% Part 23 certification
F_cert = 1.00;

% Conventional aluminum construction
CompositeFraction = 0.00;

% Tapered wing
F_taper = 1.00;

% Simple flap system assumed
F_flap_eng = 1.00;
F_flap_tool = 1.00;
F_flap_mfg = 1.00;
F_flap_dev = 1.00;
F_flap_mat = 1.00;

% Composite material correction factors
F_comp_eng = 1 + CompositeFraction;
F_comp_tool = 1 + CompositeFraction;
F_comp_mfg = 1 + 0.25 * CompositeFraction;
F_comp_dev = 1 + 0.50 * CompositeFraction;
F_comp_qc = 1 + 0.50 * CompositeFraction;

% Cabin pressurization
Pressurized = true;

if Pressurized
    F_press_eng = 1.03;
    F_press_tool = 1.01;
    F_press_dev = 1.03;
    F_press_mat = 1.01;
else
    F_press_eng = 1.00;
    F_press_tool = 1.00;
    F_press_dev = 1.00;
    F_press_mat = 1.00;
end

%% 4. Inflation Adjustment

% BLS annual-average CPI-U
CPI_2012 = 229.594;
CPI_2020 = 258.811;
CPI_2025 = 321.943;

InflationFactor = CPI_2025 / CPI_2012;
InflationFactor2020 = CPI_2025 / CPI_2020;

% Eastlake historical CER adjustment, as presented
% by Gudmundsson (1986 to 2012)
HistoricalFactor = 2.0969;

%% 5. Labor Rates

% Gudmundsson reference labor rates (2012 USD/hr)

R_engineering = 92;
R_tooling = 61;
R_manufacturing = 53;

%% 6. DAPCA IV Labor Hours

% Engineering labor hours - Eq. 2-2

H_engineering = 0.0396 ...
    * W_airframe^0.791 ...
    * V_max^1.526 ...
    * N^0.183 ...
    * F_cert ...
    * F_flap_eng ...
    * F_comp_eng ...
    * F_press_eng;

% Tooling labor hours - Eq. 2-3

H_tooling = 1.0032 ...
    * W_airframe^0.764 ...
    * V_max^0.899 ...
    * N^0.178 ...
    * Q_month^0.066 ...
    * F_taper ...
    * F_flap_tool ...
    * F_comp_tool ...
    * F_press_tool;

% Manufacturing labor hours - Eq. 2-4

H_manufacturing = 9.6613 ...
    * W_airframe^0.740 ...
    * V_max^0.543 ...
    * N^0.524 ...
    * F_cert ...
    * F_flap_mfg ...
    * F_comp_mfg;

%% 7. Engineering and Manufacturing Costs

% Engineering cost - Eq. 2-5

C_engineering = HistoricalFactor ...
    * H_engineering ...
    * R_engineering ...
    * InflationFactor;

% Tooling cost - Eq. 2-8

C_tooling = HistoricalFactor ...
    * H_tooling ...
    * R_tooling ...
    * InflationFactor;

% Manufacturing labor cost - Eq. 2-9

C_manufacturing = HistoricalFactor ...
    * H_manufacturing ...
    * R_manufacturing ...
    * InflationFactor;

%% 8. Development Support

% Gudmundsson Eq. 2-6

C_development = 0.06458 ...
    * W_airframe^0.873 ...
    * V_max^1.890 ...
    * N_prototypes^0.346 ...
    * InflationFactor ...
    * F_cert ...
    * F_flap_dev ...
    * F_comp_dev ...
    * F_press_dev;

%% 9. Flight Testing

% Gudmundsson Eq. 2-7

C_flighttest = 0.009646 ...
    * W_airframe^1.160 ...
    * V_max^1.3718 ...
    * N_prototypes^1.281 ...
    * InflationFactor ...
    * F_cert;

%% 10. Quality Control

% Gudmundsson Eq. 2-10

C_quality = 0.13 ...
    * C_manufacturing ...
    * F_cert ...
    * F_comp_qc;

%% 11. Manufacturing Materials

% Gudmundsson Eq. 2-11

C_materials = 24.896 ...
    * W_airframe^0.689 ...
    * V_max^0.624 ...
    * N^0.792 ...
    * InflationFactor ...
    * F_cert ...
    * F_flap_mat ...
    * F_press_mat;

%% 12. Hybrid-Electric Propulsion Specifications

N_turbines = 2;
TurbinePower_kW = 373;

N_generators = 2;
GeneratorPower_kW = 373;

N_motors = 8;
MotorPower_kW = 110;

N_propellers = 8;
PropellerDiameter_ft = 5;

BatteryCapacity_kWh = 150;

kW_per_hp = 0.7457;

TurbinePower_hp = TurbinePower_kW / kW_per_hp;
GeneratorPower_hp = GeneratorPower_kW / kW_per_hp;
MotorPower_hp = MotorPower_kW / kW_per_hp;

%% 13. Turboshaft Acquisition Cost

% Gudmundsson Eq. 2-14:
% Turboprop/turboshaft cost correlation.
% Used as a proxy, not a C28B supplier quotation.

TurbineCostPerHP_2012 = 377.4;

C_turbines_unit = N_turbines ...
    * TurbinePower_hp ...
    * TurbineCostPerHP_2012 ...
    * InflationFactor;

%% 14. Electric Motors and Generators

% Hybrid-electric GA aircraft study (2020):
% Electric motor cost assumption = $150/hp.
%
% Generator pricing uses the same relationship
% as an engineering proxy.

MotorCostPerHP_2020 = 150;
GeneratorCostPerHP_2020 = 150;

C_motors_unit = N_motors ...
    * MotorPower_hp ...
    * MotorCostPerHP_2020 ...
    * InflationFactor2020;

C_generators_unit = N_generators ...
    * GeneratorPower_hp ...
    * GeneratorCostPerHP_2020 ...
    * InflationFactor2020;

%% 15. Electrical Power Management

% Published hybrid-electric GA aircraft study:
% Power management cost = $150/hp.
%
% Applied to total installed motor and generator
% ratings as a preliminary integration proxy.
%
% Includes assumed inverter, rectifier, controls
% and power-management equipment costs.
% Do not add separate inverter pricing without
% checking for overlapping cost categories.

PowerManagementCostPerHP_2020 = 150;

TotalElectricalPower_hp = ...
    N_motors * MotorPower_hp ...
    + N_generators * GeneratorPower_hp;

C_power_management_unit = ...
    TotalElectricalPower_hp ...
    * PowerManagementCostPerHP_2020 ...
    * InflationFactor2020;

%% 16. Battery Acquisition Cost

% Literature-informed conceptual sensitivity.
% Entered directly in approximate 2025 USD.

BatteryCostPerKWh = 300;

C_battery_unit = BatteryCapacity_kWh ...
    * BatteryCostPerKWh;

%% 17. Propeller Acquisition Cost

% Gudmundsson Eq. 2-18
% Constant-speed propellers assumed.

C_propellers_unit = 209.69 ...
    * N_propellers ...
    * InflationFactor ...
    * PropellerDiameter_ft^2 ...
    * (MotorPower_hp / PropellerDiameter_ft)^0.12;

%% 18. Avionics

% Gudmundsson preliminary Part 23 allowance.
% May underestimate modern commercial avionics.

AvionicsCost_2012 = 15000;

C_avionics_unit = AvionicsCost_2012 ...
    * InflationFactor;

%% 19. Additional Systems Allowances

% No verified supplier pricing available.
% Editable allowances in 2025 USD per aircraft.
%
% Zero means NOT separately quantified.
% It does not mean the system has no cost.
%
% Enter only costs beyond those already included
% in manufacturing materials or power management.

C_hull_extra_unit = 0;
C_thermal_extra_unit = 0;
C_pressurization_extra_unit = 0;
C_electrical_extra_unit = 0;

C_additional_unit = ...
    C_hull_extra_unit ...
    + C_thermal_extra_unit ...
    + C_pressurization_extra_unit ...
    + C_electrical_extra_unit;

%% 20. Total Purchased Component Cost per Aircraft

C_propulsion_unit = ...
    C_turbines_unit ...
    + C_generators_unit ...
    + C_motors_unit ...
    + C_power_management_unit ...
    + C_battery_unit ...
    + C_propellers_unit;

C_components_unit = ...
    C_propulsion_unit ...
    + C_avionics_unit ...
    + C_additional_unit;

%% 21. Total Development and Production Costs

% Nonrecurring program costs

C_nonrecurring = ...
    C_engineering ...
    + C_tooling ...
    + C_development ...
    + C_flighttest;

% Recurring production costs over production run

C_recurring = ...
    C_manufacturing ...
    + C_quality ...
    + C_materials ...
    + N * C_components_unit;

C_total_program = ...
    C_nonrecurring ...
    + C_recurring;

%% 22. Unit Manufacturing and Acquisition Costs

% Average recurring cost per production aircraft

C_unit_manufacturing = C_recurring / N;

% Development and tooling amortization

C_development_per_aircraft = C_nonrecurring / N;

% Fully allocated cost per aircraft

C_unit_total = C_total_program / N;

% Selling-price scenario using margin proxy
% Margin is defined as profit / selling price.

AircraftAcquisitionPrice = ...
    C_unit_total / (1 - ProfitMargin);

ProfitPerAircraft = ...
    AircraftAcquisitionPrice - C_unit_total;

%% 23. Cost Breakdown Tables

Category = [
    "Engineering"
    "Tooling"
    "Development Support"
    "Flight Testing"
    "Manufacturing Labor"
    "Quality Control"
    "Manufacturing Materials"
    "Turboshafts"
    "Generators"
    "Electric Motors"
    "Power Management"
    "Battery"
    "Propellers"
    "Avionics"
    "Additional Allowances"
    ];

ProgramCost_USD = [
    C_engineering
    C_tooling
    C_development
    C_flighttest
    C_manufacturing
    C_quality
    C_materials
    N * C_turbines_unit
    N * C_generators_unit
    N * C_motors_unit
    N * C_power_management_unit
    N * C_battery_unit
    N * C_propellers_unit
    N * C_avionics_unit
    N * C_additional_unit
    ];

CostPerAircraft_USD = ProgramCost_USD / N;

PercentOfProgram = ...
    100 * ProgramCost_USD / C_total_program;

CostBreakdown = table( ...
    Category, ...
    ProgramCost_USD, ...
    CostPerAircraft_USD, ...
    PercentOfProgram);

%% 24. Display Results

fprintf('\n');
fprintf('==========================================\n');
fprintf('    ANSER - MODIFIED GA DAPCA IV ANALYSIS\n');
fprintf('==========================================\n');

fprintf('\nAIRCRAFT INPUTS\n');
fprintf('MTOW: %.0f lb\n', MTOW);
fprintf('OEW: %.0f lb\n', OEW);
fprintf('Estimated airframe weight: %.0f lb\n', W_airframe);
fprintf('Maximum speed: %.0f KTAS\n', V_max);
fprintf('Production quantity: %.0f aircraft\n', N);
fprintf('Annual production: %.1f aircraft/year\n', AnnualProduction);
fprintf('Flight-test prototypes: %d\n', N_prototypes);
fprintf('Pressurized cabin assumption: %d\n', Pressurized);
fprintf('Cost year: 2025 USD\n');

fprintf('\nLABOR HOURS\n');
fprintf('Engineering hours: %.0f\n', H_engineering);
fprintf('Tooling hours: %.0f\n', H_tooling);
fprintf('Manufacturing hours: %.0f\n', H_manufacturing);
fprintf('Manufacturing hours per aircraft: %.0f\n', ...
    H_manufacturing / N);

fprintf('\nCOST BREAKDOWN\n');
disp(CostBreakdown);

fprintf('\nPROGRAM ECONOMICS\n');

fprintf('Nonrecurring program cost: $%.2f million\n', ...
    C_nonrecurring / 1e6);

fprintf('Recurring production cost: $%.2f million\n', ...
    C_recurring / 1e6);

fprintf('Total program cost: $%.2f million\n', ...
    C_total_program / 1e6);

fprintf('\nUNIT AIRCRAFT ECONOMICS\n');

fprintf('Propulsion cost per aircraft: $%.0f\n', ...
    C_propulsion_unit);

fprintf('Average recurring manufacturing cost: $%.0f\n', ...
    C_unit_manufacturing);

fprintf('Development allocation per aircraft: $%.0f\n', ...
    C_development_per_aircraft);

fprintf('Fully allocated unit cost: $%.0f\n', ...
    C_unit_total);

fprintf('Assumed selling-price margin: %.1f%%\n', ...
    100 * ProfitMargin);

fprintf('Estimated acquisition price: $%.0f\n', ...
    AircraftAcquisitionPrice);

fprintf('Estimated profit per aircraft: $%.0f\n', ...
    ProfitPerAircraft);

%% 25. Production Quantity Sensitivity

ProductionQuantities = [86 173 259 345 500];

UnitManufacturing = zeros(size(ProductionQuantities));
UnitDevelopment = zeros(size(ProductionQuantities));
UnitTotal = zeros(size(ProductionQuantities));
AcquisitionPrice = zeros(size(ProductionQuantities));

for i = 1:length(ProductionQuantities)

    Ni = ProductionQuantities(i);

    % Rescale quantity-dependent DAPCA relationships.
    % Production duration remains fixed at five years.

    CE = C_engineering * (Ni/N)^0.183;

    CT = C_tooling ...
        * (Ni/N)^0.178 ...
        * (Ni/N)^0.066;

    CM = C_manufacturing * (Ni/N)^0.524;

    CQ = 0.13 * CM * F_cert * F_comp_qc;

    CMA = C_materials * (Ni/N)^0.792;

    CNR = CE + CT + C_development + C_flighttest;

    CR = CM + CQ + CMA + Ni*C_components_unit;

    UnitManufacturing(i) = CR/Ni;

    UnitDevelopment(i) = CNR/Ni;

    UnitTotal(i) = (CR+CNR)/Ni;

    AcquisitionPrice(i) = ...
        UnitTotal(i)/(1-ProfitMargin);

end

ProductionSensitivity = table( ...
    ProductionQuantities', ...
    UnitManufacturing', ...
    UnitDevelopment', ...
    UnitTotal', ...
    AcquisitionPrice', ...
    'VariableNames', { ...
    'AircraftProduced', ...
    'ManufacturingCost_USD', ...
    'DevelopmentAllocation_USD', ...
    'FullyAllocatedCost_USD', ...
    'AcquisitionPrice_USD'});

fprintf('\nPRODUCTION QUANTITY SENSITIVITY\n');
disp(ProductionSensitivity);

%% 26. Aircraft Program Cost Breakdown

figure('Color','w');

idx = ProgramCost_USD > 0;

barh(categorical(Category(idx)), ...
    CostPerAircraft_USD(idx)/1e6);

xlabel('Allocated Cost per Aircraft (Million USD)');
title('Anser DAPCA IV Cost Breakdown');
grid on;

set(gca,'FontName','Times New Roman','FontSize',12);

%% 27. Production Quantity Sensitivity Plot

figure('Color','w');

plot(ProductionQuantities, ...
    UnitManufacturing/1e6, ...
    '-o','LineWidth',2);

hold on;

plot(ProductionQuantities, ...
    UnitTotal/1e6, ...
    '-s','LineWidth',2);

plot(ProductionQuantities, ...
    AcquisitionPrice/1e6, ...
    '-d','LineWidth',2);

xlabel('Aircraft Produced Over Five Years');
ylabel('Cost per Aircraft (Million USD)');

title('Anser Production Quantity Cost Sensitivity');

legend('Recurring Manufacturing Cost', ...
    'Fully Allocated Unit Cost', ...
    'Estimated Acquisition Price', ...
    'Location','best');

grid on;

set(gca,'FontName','Times New Roman','FontSize',12);

%% 28. Manufacturing Cost Breakdown

figure('Color','w');

ProductionComponents = [
    C_manufacturing/N
    C_quality/N
    C_materials/N
    C_propulsion_unit
    C_avionics_unit
    C_additional_unit
    ];

ProductionLabels = {
    'Manufacturing Labor'
    'Quality Control'
    'Materials'
    'Hybrid-Electric Propulsion'
    'Avionics'
    'Additional Allowances'
    };

idx = ProductionComponents > 0;

pie(ProductionComponents(idx));

legend(ProductionLabels(idx),'Location','eastoutside');

title('Anser Recurring Manufacturing Cost Breakdown');

set(gca,'FontName','Times New Roman','FontSize',12);

%% 29. Export Results

writetable(CostBreakdown, ...
    'Anser_DAPCA_IV_CostBreakdown.csv');

writetable(ProductionSensitivity, ...
    'Anser_DAPCA_IV_ProductionSensitivity.csv');

fprintf('\nResults exported to CSV files.\n');

%% 30. Limitations

fprintf('\nMODEL LIMITATIONS\n');

fprintf(['Structural mass uses an approximate ', ...
    'fraction of OEW.\n']);

fprintf(['Propulsion component costs are ', ...
    'parametric estimates, not supplier quotes.\n']);

fprintf(['Pressurization factors do not include ', ...
    'additional structural mass or power demand.\n']);

fprintf(['Specialized hull, cooling and electrical ', ...
    'installation costs require further validation.\n']);

fprintf(['Production volume and profit margin are ', ...
    'Caravan-informed scenarios, not confirmed data.\n']);

fprintf(['Prototype hardware, product liability, ', ...
    'financing and contingency are not separately ', ...
    'quantified.\n']);

fprintf('==========================================\n');
