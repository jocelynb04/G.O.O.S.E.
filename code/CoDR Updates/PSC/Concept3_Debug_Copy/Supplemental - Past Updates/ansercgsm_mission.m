%% The Anser (G.O.O.S.E.) - Mission Leg CG and Static Margin Analysis
% Legs: 1 = Taxi, 2 = Takeoff, 3 = Climb, 4 = Cruise, 5 = Descent, 6 = Landing
% Units: lengths in [ft], areas in [ft^2], weights in [lb], angles/slopes in [deg] or [1/rad]
clear; clc;

%% 1. Aircraft Geometry & Neutral Point Inputs (Slides 25, 36, 37, 68 & Weight Sheet)
c_bar     = 6.33188659893834;   % Mean aerodynamic chord (MAC) [ft]
x_wing_le = 18.0;               % Wing MAC leading-edge X location [ft]
L_fuse    = 52.5;               % Fuselage length [ft]
S_w       = 380.0;              % Wing area [ft^2]
S_t       = 92.242;             % Horizontal tail area [ft^2]
b_w       = 60.0;               % Wingspan [ft]
AR_w      = b_w^2 / S_w;        % Wing aspect ratio (~9.47)

% Horizontal tail moment arm l_t estimate:
% Using Slide 68 Eq. 3 baseline x_ac,w = 18.0 + 0.25*c_bar (~19.58 ft) to
% Horizontal Stabilizer location (46.5 ft from weight table) -> ~26.92 ft
x_ht_loc  = 46.5;
l_t_est   = x_ht_loc - (x_wing_le + 0.25 * c_bar);
VH_base   = (S_t * l_t_est) / (c_bar * S_w);  % ~1.031

% Phase-varying inputs across [Taxi, Takeoff, Climb, Cruise, Descent, Landing]
x_ac_w  = [19.58, 19.50, 19.52, 19.58, 19.55, 19.52];   % Wing aerodynamic center [ft]
VH      = VH_base * ones(1, 6);                         % Horizontal tail volume ratio [-]
aw      = [5.20,  5.35,  5.30,  5.15,  5.20,  5.25];    % Wing lift-curve slope [1/rad]
at      = [3.85,  3.85,  3.85,  3.85,  3.85,  3.85];    % Tail lift-curve slope [1/rad]
deps_da = [0.38,  0.42,  0.40,  0.36,  0.37,  0.40];    % Downwash gradient d(eps)/d(alpha) [-]
eta_t   = [1.00,  1.08,  1.05,  0.98,  0.96,  1.00];    % Tail dynamic pressure ratio q_t/q_inf [-]

% Stick-fixed neutral point per flight phase [ft] (Slide 68 Eq. 6)
x_np = x_ac_w + c_bar .* VH .* (at ./ aw) .* (1 - deps_da) .* eta_t;

%% 2. Component Weights [lb] and Longitudinal Moment Arms [ft] (Slide 37 & Weight Sheet)
legs = {'Taxi', 'Takeoff', 'Climb', 'Cruise', 'Descent', 'Landing'};
nLegs = numel(legs);

% Fixed / non-fuel component weights [lb] (Structures + Propulsion + Fixed Equipment + Crew/Pax/Bag)
W_fuse      = 1297.18;   % Fuselage [lb]
W_wing      = 1514.01;   % Main wing [lb]
W_htail     = 142.81;    % Horizontal stabilizer [lb]
W_vtail     = 149.59;    % Vertical stabilizer [lb]
W_floats    = 205.56;    % Stabilizer floats + struts [lb]
W_gear      = 666.93;    % Main landing gear [lb]
W_motors    = 499.12;    % E800 motors (8) [lb]
W_turbos    = 476.20;    % Rolls-Royce 250-C28B turboshafts (2) [lb]
W_batt      = 1322.77;   % Battery pack [lb]
W_props     = 264.60;    % Propellers (8) [lb]
W_gens      = 411.20;    % Generators (2) [lb]
W_fuel_tank = 80.00;     % Fuel tank [lb]
W_lav       = 14.50;     % Lavatory [lb]
W_seats     = 390.00;    % Seats [lb]
W_ecs       = 130.00;    % ECS system [lb]
W_misc      = 139.00;    % Misc. [lb]
W_crew      = 360.00;    % Crew [lb]
W_pax       = 1620.00;   % Passengers [lb]
W_bag       = 450.00;    % Baggage [lb]

% Longitudinal moment arms x_i [ft from datum] (exact Loc (ft) from Weight Breakdown sheet)
x_fuse      = 24.6;      % Fuselage [ft]
x_wing      = 22.0;      % Main wing [ft]
x_htail     = 46.5;      % Horizontal stabilizer [ft]
x_vtail     = 47.4;      % Vertical stabilizer [ft]
x_floats    = 23.7;      % Stabilizer floats + struts [ft]
x_gear      = 23.0;      % Main landing gear [ft]
x_motors    = 16.0;      % E800 motors (8) [ft]
x_turbos    = 22.0;      % RR 250-C28B turboshafts (2) [ft]
x_batt      = 22.0;      % Battery pack [ft]
x_props     = 16.2;      % Propellers (8) [ft]
x_gens      = 22.0;      % Generators (2) [ft]
x_fuel_tank = 22.0;      % Fuel tank [ft]
x_lav       = 25.0;      % Lavatory [ft]
x_seats     = 14.5;      % Seats [ft]
x_ecs       = 22.0;      % ECS system [ft]
x_misc      = 24.6;      % Misc. [ft]
x_crew      = 7.0;       % Crew [ft]
x_pax       = 16.2;      % Passengers [ft]
x_bag       = 27.0;      % Baggage [ft]

% Mission fuel weight per leg [lb] (starts at 1,993 lb mission fuel from Weight Breakdown sheet)
W_fuel_start = 1993.0;
fuel_burn_per_leg = [53, 120, 220, 1250, 200, 100];  % Sum = 1,943 lb burned; 50 lb reserve at end
x_fuel = 22.0;                                        % Mission fuel centroid [ft]

W_fuel = zeros(1, nLegs);
rem_fuel = W_fuel_start;
for k = 1:nLegs
    rem_fuel = max(rem_fuel - fuel_burn_per_leg(k), 0);
    W_fuel(k) = rem_fuel;
end

%% 3. CG and Static Margin Calculation per Mission Leg
x_cg    = zeros(1, nLegs);
SM      = zeros(1, nLegs);
SM_pct  = zeros(1, nLegs);
W_total = zeros(1, nLegs);

w_fixed = [W_fuse, W_wing, W_htail, W_vtail, W_floats, W_gear, ...
           W_motors, W_turbos, W_batt, W_props, W_gens, ...
           W_fuel_tank, W_lav, W_seats, W_ecs, W_misc, ...
           W_crew, W_pax, W_bag];

x_fixed = [x_fuse, x_wing, x_htail, x_vtail, x_floats, x_gear, ...
           x_motors, x_turbos, x_batt, x_props, x_gens, ...
           x_fuel_tank, x_lav, x_seats, x_ecs, x_misc, ...
           x_crew, x_pax, x_bag];

for k = 1:nLegs
    w_vec = [w_fixed, W_fuel(k)];
    x_vec = [x_fixed, x_fuel];

    W_total(k) = sum(w_vec);
    x_cg(k)    = sum(w_vec .* x_vec) / W_total(k);
    SM(k)      = (x_np(k) - x_cg(k)) / c_bar;
    SM_pct(k)  = SM(k) * 100;
end

%% 4. Display Results Table
results = table(legs', W_total', W_fuel', x_cg', x_np', SM', SM_pct', ...
    'VariableNames', {'Mission Leg', 'Total Weight', 'Remaining Fuel Weight', 'x_cg', 'x_np', 'Static Margin (MAC)', 'Static Margin (%)'});
disp(results);

%% 5. Plot x_cg and Static Margin Across Mission Legs
figure('Name', 'The Anser - Mission CG and Static Margin', 'Color', 'w');

subplot(2,1,1);
plot(1:nLegs, x_cg, '-o', 'LineWidth', 1.8, 'MarkerSize', 7); hold on;
plot(1:nLegs, x_np, '--s', 'LineWidth', 1.5, 'MarkerSize', 6);
grid on;
xticks(1:nLegs); xticklabels(legs);
ylabel('Longitudinal Position [ft]');
title('CG and Neutral Point Across Mission Legs');
legend('x_{cg}', 'x_{np}', 'Location', 'best');

subplot(2,1,2);
plot(1:nLegs, SM_pct, '-d', 'LineWidth', 1.8, 'MarkerSize', 7); hold on;

yline(0, 'r--', 'LineWidth', 1.2);
grid on;
xticks(1:nLegs); xticklabels(legs);
ylabel('Static Margin [% MAC]');
xlabel('Mission Leg');
title('Static Margin Across Mission Legs');
legend('Static Margin (% MAC)',  'Neutral Stability (0%)', 'Location', 'best');