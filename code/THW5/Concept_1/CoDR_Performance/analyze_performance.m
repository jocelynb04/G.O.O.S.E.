function results = analyze_performance(outputDir, thw5Dir)
%ANALYZE_PERFORMANCE Reproduce the THW5 Concept 1 and Caravan CoDR study.
%   With this file in THW5/Concept_1/CoDR_Performance:
%       results = analyze_performance;
%   From another folder, provide the THW5 path:
%       results = analyze_performance("results_matlab", "C:/path/to/THW5");
%   Inputs are the revised Concept 1 JSON and saved OpenVSP/MATLAB results,
%   and the stock THW5 Grand Caravan EX Amphibian JSON. No toolboxes needed.

arguments
    outputDir (1,1) string = ""
    thw5Dir (1,1) string = ""
end
here = string(fileparts(mfilename('fullpath')));
if outputDir == ""
    outputDir = fullfile(here, "results_matlab");
end
if thw5Dir == ""
    thw5Dir = fileparts(fileparts(here));
end
conceptDir = fullfile(thw5Dir, "Concept_1", "Jason_Edits");
caravanDir = fullfile(thw5Dir, "Cessna_208");
assert(isfolder(conceptDir) && isfolder(caravanDir), ...
    'Could not find the Concept 1 and Caravan inputs. Pass the THW5 folder as the second argument.');

c = struct('fpsPerKnot', 6076.115/3600, 'kWPerHp', 0.745699872, ...
    'lbPerKg', 2.20462262, 'g', 32.174);
[cfg, concept, caravan, ref] = loadInputs(conceptDir, caravanDir, c);
rfp = designMission(cfg);
regional = rfp;
regional.distance = 300;
regional.ktas = 150;
regional.payload = 800;

design = conceptMission(concept, concept.maxWeight, rfp, cfg, c);
conceptRfp = missionRow("RFP design point", concept, rfp, concept.maxWeight, ...
    design, "Fixed design weight");
[conceptRegional, conceptLedger] = dispatchCase(concept, regional, ...
    @(w) conceptMission(concept, w, regional, cfg, c), "Matched regional leg");
[caravanRegional, caravanLedger] = dispatchCase(caravan, regional, ...
    @(w) caravanMission(caravan, w, regional, cfg, c, 1), "Matched regional leg");
caravanLong = rfp;
caravanLong.ktas = regional.ktas;
caravanRfp = dispatchCase(caravan, caravanLong, ...
    @(w) caravanMission(caravan, w, caravanLong, cfg, c, 1), "RFP distance and payload at 150 KTAS");

results = struct;
results.mission_comparison = struct2table([conceptRfp; conceptRegional; caravanRegional; caravanRfp]);
results.mission_segments = [ ...
    phaseTable(conceptRfp.Case, concept.name, design, cfg); ...
    phaseTable(conceptRegional.Case, concept.name, conceptLedger, cfg); ...
    phaseTable(caravanRegional.Case, caravan.name, caravanLedger, cfg)];
results.performance_checks = performanceChecks(concept, caravan, rfp, design, cfg, ref, c);
results.fuel_sensitivity = fuelSensitivity(concept, rfp, design, cfg, c);
results.caravan_ground_fuel_sensitivity = groundSensitivity(caravan, regional, conceptLedger, cfg, c);
results.cruise_curves = cruiseCurves(concept, caravan, rfp.altitude, c);
results.early_return_assist = earlyReturn(concept, design, cfg, c);
results.archived_model_check = verifyArchive(conceptDir, concept, design);
results.water_performance_sensitivity = waterSensitivity(concept, cfg, c);

if ~isfolder(outputDir)
    mkdir(outputDir);
end
for field = string(fieldnames(results))'
    writetable(results.(field), fullfile(outputDir, field + ".csv"));
end
for row = [conceptRfp, conceptRegional, caravanRegional, caravanRfp]
    fprintf('%s / %s: %.1f lb dispatch fuel, %.1f lb/hr cruise\n', ...
        row.Aircraft, row.Case, row.Dispatch_fuel_lb, row.Average_cruise_fuel_lb_hr);
end
fprintf('Archived MATLAB checks passed. CSV files saved to %s\n', outputDir);
end

function [cfg, concept, caravan, ref] = loadInputs(conceptDir, caravanDir, c)
cfgPath = fullfile(conceptDir, "Concept1_requirements.json");
if ~isfile(cfgPath)
    cfgPath = fullfile(conceptDir, "Concept1_requirements_template.json");
end
cfg = jsondecode(fileread(cfgPath));
design = cfg.analysis_design;
geo = cfg.geometry;
prop = cfg.propulsion;
openvsp = geo.openvsp;
[~, source, extension] = fileparts(replace(string(openvsp.source_file), "\", "/"));
verifyGeometryHash(fullfile(conceptDir, string(source) + string(extension)), string(openvsp.source_sha256));
areas = rmfield(openvsp.wetted_areas_ft2, 'Propellers');
wet = sum(cell2mat(struct2cell(areas)));
weights = readtable(fullfile(conceptDir, "results", "OpenVSP_weight_breakdown.csv"), 'TextType', 'string');
originalEmpty = weights.values(weights.names == "total");
assert(isscalar(originalEmpty), 'Expected a single total in the OpenVSP weight breakdown.');
bareMotor = design.electric_rating_hp * c.kWPerHp / prop.motor_specific_power_kW_kg * c.lbPerKg;
oldAllowance = bareMotor * (cfg.weights.concept1.motor_installation_factor - 1);
emptyInstalled = originalEmpty - oldAllowance + design.hybrid_installation_allowance_lbf;
cd0 = cfg.aerodynamics.Cfe * design.skin_friction_factor * wet / geo.reference_area_ft2;
concept = aircraft("Concept 1", geo.reference_area_ft2, geo.reference_span_ft, ...
    geo.AR, cd0, design.turbine_rating_hp, prop.turboprop_BSFC_lb_per_hp_hr, ...
    prop, 0, design.takeoff_weight_lbf, emptyInstalled, Inf);

caravanCfg = jsondecode(fileread(fullfile(caravanDir, "config", "GrandCaravanEX_requirements_IHW3.json")));
ref = caravanCfg.reference_aircraft.published;
geo = caravanCfg.geometry;
prop = caravanCfg.propulsion;
area = ref.wing_area_ft2;
span = ref.wing_span_ft;
taper = geo.taper_ratio;
fuselage = geo.fuselage;
chord = 2 * area / (span * (1 + taper));
mac = (2/3) * chord * (1 + taper + taper^2) / (1 + taper);
width = fuselage.width_ft;
height = fuselage.height_ft;
covered = chord * width * (1 - (1 - taper) * width / (2 * span));
hTail = geo.horizontal_tail;
vTail = geo.vertical_tail;
sh = hTail.volume_coefficient * area * mac / hTail.arm_ft;
sv = vTail.volume_coefficient * area * span / vTail.arm_ft;
tcWing = (geo.thickness_ratio_root + geo.thickness_ratio_tip) / 2;
fuselageWet = 1.7 * ((width + height) * (fuselage.nose_length_ft/2 + fuselage.constant_length_ft) ...
    + (width + height + fuselage.tailcone_end_width_ft + fuselage.tailcone_end_height_ft) ...
    * fuselage.tailcone_length_ft/2);
wet = (area - covered) * (1.977 + 0.52 * tcWing) + fuselageWet ...
    + sh * (1.977 + 0.52 * hTail.thickness_ratio) + sv * (1.977 + 0.52 * vTail.thickness_ratio);
cd0 = caravanCfg.aerodynamics.Cfe * wet / area + caravanCfg.caravan.float_drag_increment_assumed;
caravan = aircraft("Cessna 208B EX Amphibian", area, span, span^2 / area, cd0, ref.engine_shp, ...
    prop.BSFC_lb_per_hp_hr, prop, 0.65, ref.MTOW_lbf, ref.basic_empty_weight_lbf, ref.usable_fuel_lbf);
end

function verifyGeometryHash(path, expected)
fid = fopen(path, 'rb');
assert(fid >= 0, 'Could not open revised OpenVSP geometry at %s.', path);
closeFile = onCleanup(@() fclose(fid));
bytes = fread(fid, '*uint8')';
bytes(bytes == 13 & [bytes(2:end), uint8(0)] == 10) = [];
digest = java.security.MessageDigest.getInstance('SHA-256');
digest.update(typecast(bytes, 'int8'));
actual = lower(string(reshape(dec2hex(typecast(digest.digest(), 'uint8'), 2).', 1, [])));
assert(actual == expected, 'Refresh the Concept 1 OpenVSP geometry summary.');
end

function ac = aircraft(name, area, span, ar, cd0, rating, bsfc, prop, lapse, weight, empty, capacity)
ac = struct('name', name, 'area', area, 'span', span, 'ar', ar, 'cd0', cd0, ...
    'rating', rating, 'bsfc', bsfc, 'etaCruise', prop.eta_p_cruise, 'etaClimb', prop.eta_p_climb, ...
    'etaLoiter', prop.eta_p_loiter, 'lapseExponent', lapse, 'maxWeight', weight, ...
    'emptyInstalled', empty, 'fuelCapacity', capacity);
end

function mission = designMission(cfg)
profile = cfg.missions.std_mission;
segments = profile.segments;
if ~iscell(segments)
    segments = num2cell(segments);
end
types = string(cellfun(@(s) s.type, segments, 'UniformOutput', false));
cruiseSegment = segments{types == "cruise"};
loiterSegment = segments{types == "loiter"};
requirements = cfg.aircraft_requirements;
payload = (requirements.passengers + requirements.pilots) * requirements.occupant_weight_lb ...
    + requirements.passengers * requirements.passenger_baggage_lb_each;
mission = struct('distance', cruiseSegment.distance_nm, 'ktas', cruiseSegment.ktas, ...
    'altitude', cruiseSegment.alt_ft, 'reserveMin', loiterSegment.time_min, ...
    'reserveKtas', loiterSegment.ktas, 'reserveAlt', loiterSegment.alt_ft, ...
    'payload', payload, 'climbSteps', profile.climb_segments, 'cruiseSteps', profile.cruise_segments);
end

function rho = density(altitude)
temperature = 288.15 - 0.0065 * altitude * 0.3048;
pressureRatio = (temperature / 288.15) .^ (9.80665 / (287.05287 * 0.0065));
rho = 101325 * pressureRatio ./ (287.05287 * temperature) * 0.3048^3 / 14.5939029;
end

function k = inducedFactor(ac, deltaE)
oswald = 1.78 * (1 - 0.045 * ac.ar^0.68) - 0.64;
k = 1 / (pi * ac.ar * (oswald + deltaE));
end

function hp = availableHp(ac, altitude)
hp = ac.rating * (density(altitude) / density(0)) .^ ac.lapseExponent;
end

function drag = dragForce(ac, weight, altitude, fps, deltaCd0, deltaE)
qs = 0.5 * density(altitude) .* fps.^2 * ac.area;
drag = qs * (ac.cd0 + deltaCd0) + inducedFactor(ac, deltaE) * weight.^2 ./ qs;
end

function [roc, hp] = climbCondition(ac, weight, altitude, deltaCd0, deltaE, clLimit, availableFraction)
cd0 = ac.cd0 + deltaCd0;
k = inducedFactor(ac, deltaE);
cl = min(sqrt(3 * cd0 / k), clLimit);
speed = sqrt(2 * weight / (density(altitude) * ac.area * cl));
drag = weight * (cd0 + k * cl^2) / cl;
hp = availableHp(ac, altitude) * availableFraction;
roc = (550 * ac.etaClimb * hp - drag * speed) / weight;
end

function weight = climb(ac, weight, startAlt, finishAlt, steps)
band = (finishAlt - startAlt) / steps;
for i = 1:steps
    [roc, hp] = climbCondition(ac, weight, startAlt + (i - 0.5) * band, 0, 0, Inf, 1);
    assert(roc > 0, '%s cannot climb at the modeled weight.', ac.name);
    weight = weight - ac.bsfc * hp * band / roc / 3600;
end
end

function weight = cruise(ac, weight, mission, c)
speed = mission.ktas * c.fpsPerKnot;
distanceMi = mission.distance * 1.15077945 / mission.cruiseSteps;
for i = 1:mission.cruiseSteps
    drag = dragForce(ac, weight, mission.altitude, speed, 0, 0);
    weight = weight * exp(-distanceMi * ac.bsfc * drag / (375 * ac.etaCruise * weight));
end
end

function weight = loiter(ac, weight, mission, c)
speed = mission.reserveKtas * c.fpsPerKnot;
drag = dragForce(ac, weight, mission.reserveAlt, speed, 0, 0);
weight = weight * exp(-(mission.reserveMin/60) * speed * ac.bsfc * drag / (550 * ac.etaLoiter * weight));
end

function state = electricPath(ac, weight, cfg, c, isBalk, delay)
profile = cfg.missions.std_mission.electric_final_approach;
prop = cfg.propulsion;
aero = cfg.aerodynamics;
speed = profile.ktas * 6076.11549 / 3600;
if isBalk
    startAlt = profile.end_alt_ft;
    finishAlt = profile.start_alt_ft;
    angle = atan(0.03);
    eta = prop.eta_p_takeoff;
    flap = "landing";
else
    startAlt = profile.start_alt_ft;
    finishAlt = profile.end_alt_ft;
    angle = deg2rad(profile.flight_path_angle_deg);
    eta = prop.eta_p_landing;
    flap = "takeoff";
end
vertical = speed * sin(angle);
duration = (finishAlt - startAlt) / vertical;
steps = ceil(duration / profile.time_step_s);
edges = unique([linspace(0, duration, steps + 1), min(delay, duration)]);
hours = diff(edges) / 3600;
midpoint = (edges(1:end-1) + edges(2:end)) / 2;
altitudes = startAlt + vertical * midpoint;
lift = weight * cos(angle);
cl = lift ./ (0.5 * density(altitudes) * speed^2 * ac.area);
assert(all(cl <= aero.("CLmax_" + flap) - aero.CL_stall_margin), ...
    'Electric flight path exceeds the modeled lift margin.');
drag = dragForce(ac, lift, altitudes, speed, aero.("delta_CD0_flaps_" + flap), ...
    aero.("delta_e_flaps_" + flap));
demand = max(0, (drag * speed + weight * vertical) / (550 * eta));
cap = 0.95 * cfg.analysis_design.electric_rating_hp;
turbine = max(0, demand - cap) .* (midpoint >= delay);
electric = demand - turbine;
busEff = prop.eta_motor * prop.eta_inverter * prop.eta_gearbox;
state = struct('draw', sum(electric .* hours) * c.kWPerHp / busEff, ...
    'electricHp', max(electric), 'turbineHp', max(turbine), 'fuel', sum(turbine .* hours) * ac.bsfc);
end

function battery = pack(cfg, c)
prop = cfg.propulsion;
design = cfg.analysis_design;
busEff = prop.eta_motor * prop.eta_inverter * prop.eta_gearbox;
busKw = design.electric_rating_hp * c.kWPerHp / busEff;
retained = busKw / design.discharge_C;
nameplate = retained / design.capacity_retention;
battery = struct('weight', nameplate * 1000 / design.pack_Wh_kg * c.lbPerKg, ...
    'retained', retained, 'nameplate', nameplate, 'busKw', busKw);
end

function [stored, fuel] = recharge(ac, weight, altitude, ktas, eta, deficit, hours, retained, c)
speed = ktas * c.fpsPerKnot;
requiredHp = dragForce(ac, weight, altitude, speed, 0, 0) * speed / (550 * eta);
headroom = max(0, availableHp(ac, altitude) - requiredHp) * c.kWPerHp * 0.95;
stored = min(deficit, min([30, retained, headroom]) * hours * 0.95);
fuel = ac.bsfc * stored / (0.95^2 * c.kWPerHp);
end

function ledger = conceptMission(ac, weight, mission, cfg, c)
profile = cfg.missions.std_mission;
transition = profile.electric_final_approach.start_alt_ft;
segments = profile.segments;
if iscell(segments)
    takeoff = segments{1};
else
    takeoff = segments(1);
end
battery = pack(cfg, c);
takeoffDraw = battery.busKw * takeoff.time_min / 60;
cruiseStart = climb(ac, weight, 0, mission.altitude, mission.climbSteps);
cruiseEndBeforeCharge = cruise(ac, cruiseStart, mission, c);
departureDeficit = 0;
for iteration = 1:20
    [cruiseStored, cruiseChargeFuel] = recharge(ac, cruiseStart, mission.altitude, mission.ktas, ...
        ac.etaCruise, departureDeficit + takeoffDraw, mission.distance / mission.ktas, battery.retained, c);
    cruiseEnd = cruiseEndBeforeCharge - cruiseChargeFuel;
    firstApproachWeight = 0.992 * cruiseEnd;
    approach = electricPath(ac, firstApproachWeight, cfg, c, false, Inf);
    balk = electricPath(ac, firstApproachWeight, cfg, c, true, cfg.analysis_design.assist_delay_seconds);
    afterBalk = departureDeficit + takeoffDraw - cruiseStored + approach.draw + balk.draw;
    reserveStart = climb(ac, firstApproachWeight - balk.fuel, transition, mission.reserveAlt, mission.climbSteps);
    loiterEnd = loiter(ac, reserveStart, mission, c);
    [reserveStored, reserveChargeFuel] = recharge(ac, reserveStart, mission.reserveAlt, mission.reserveKtas, ...
        ac.etaLoiter, afterBalk, mission.reserveMin / 60, battery.retained, c);
    finalDescentStart = loiterEnd - reserveChargeFuel;
    landingWeight = 0.992 * finalDescentStart;
    final = electricPath(ac, landingWeight, cfg, c, false, Inf);
    arrivalDeficit = afterBalk - reserveStored + final.draw;
    if abs(departureDeficit - arrivalDeficit) < 1e-8
        break
    end
    departureDeficit = arrivalDeficit;
end
assert(iteration < 20, 'Repeat-mission charge balance did not converge.');

phase = ["Water takeoff"; "Initial turboprop climb"; "Cruise with recharge"; ...
    "Descent to 500 ft"; "Electric approach"; "Balked landing"; "Turboprop climb to reserve"; ...
    "IFR reserve loiter with recharge"; "Descent to final approach"; "Electric final approach"; "Water landing run"];
fuel = [0; weight - cruiseStart; cruiseStart - cruiseEnd; cruiseEnd - firstApproachWeight; ...
    0; balk.fuel; firstApproachWeight - balk.fuel - reserveStart; reserveStart - finalDescentStart; ...
    finalDescentStart - landingWeight; 0; 0];
draw = [takeoffDraw; 0; 0; 0; approach.draw; balk.draw; 0; 0; 0; final.draw; 0];
stored = [0; 0; cruiseStored; 0; 0; 0; 0; reserveStored; 0; 0; 0];
deficits = departureDeficit + cumsum(draw - stored);
assert(abs(sum(fuel) - (weight - landingWeight)) < 1e-7, 'Fuel ledger did not balance.');
assert(abs(deficits(end) - departureDeficit) < 1e-7, 'Battery ledger did not balance.');
assert(max([departureDeficit; deficits]) <= 0.8 * battery.retained, 'Battery falls below its SOC limit.');
assert(max([approach.electricHp, balk.electricHp, final.electricHp]) <= cfg.analysis_design.electric_rating_hp, ...
    'Electric flight path exceeds the installed motor rating.');
ledger = makeLedger(phase, fuel, draw, stored, 6, weight - firstApproachWeight, cruiseStart - cruiseEnd);
ledger.batteryLb = battery.weight;
ledger.nameplate = battery.nameplate;
ledger.chargeFuel = cruiseChargeFuel + reserveChargeFuel;
ledger.departureSoc = 1 - departureDeficit / battery.retained;
ledger.minSoc = 1 - max([departureDeficit; deficits]) / battery.retained;
ledger.endSoc = 1 - deficits(end) / battery.retained;
end

function ledger = caravanMission(ac, weight, mission, cfg, c, groundFactor)
transition = cfg.missions.std_mission.electric_final_approach.start_alt_ft;
liftoff = (1 - 0.016 * groundFactor) * weight;
cruiseStart = climb(ac, liftoff, 0, mission.altitude, mission.climbSteps);
cruiseEnd = cruise(ac, cruiseStart, mission, c);
descentEnd = 0.992 * cruiseEnd;
reserveStart = climb(ac, descentEnd, transition, mission.reserveAlt, mission.climbSteps);
reserveEnd = loiter(ac, reserveStart, mission, c);
landingStart = 0.992 * reserveEnd;
landingFraction = 1 - 0.008 * groundFactor;
finalWeight = landingFraction * landingStart;
phase = ["Start, taxi and takeoff proxy"; "Initial climb"; "Cruise"; "Descent to 500 ft"; ...
    "Missed approach and climb to reserve proxy"; "IFR reserve loiter"; "Final descent"; "Landing proxy"];
fuel = [weight - liftoff; liftoff - cruiseStart; cruiseStart - cruiseEnd; cruiseEnd - descentEnd; ...
    descentEnd - reserveStart; reserveStart - reserveEnd; reserveEnd - landingStart; landingStart - finalWeight];
assert(abs(sum(fuel) - (weight - finalWeight)) < 1e-7, 'Caravan fuel ledger did not balance.');
ledger = makeLedger(phase, fuel, zeros(size(fuel)), zeros(size(fuel)), 5, ...
    weight - landingFraction * descentEnd, cruiseStart - cruiseEnd);
end

function ledger = makeLedger(phase, fuel, draw, stored, reserveStart, tripFuel, cruiseFuel)
ledger = struct('phase', phase, 'fuel', fuel, 'draw', draw, 'stored', stored, ...
    'reserveStart', reserveStart, 'tripFuel', tripFuel, 'cruiseFuel', cruiseFuel, ...
    'dispatchFuel', sum(fuel), 'batteryLb', 0, 'nameplate', 0, 'chargeFuel', 0, ...
    'departureSoc', NaN, 'minSoc', NaN, 'endSoc', NaN);
end

function [row, ledger] = dispatchCase(ac, mission, run, name)
weight = ac.maxWeight;
[ledger, margin] = evaluate(weight);
status = "Fuel budget exceeded at design weight limit";
if margin >= 0
    weight = bisect(ac.emptyInstalled + mission.payload, weight, @isBelowClosure);
    ledger = evaluate(weight);
    status = "Fuel mass closes";
end
row = missionRow(name, ac, mission, weight, ledger, status);

    function [caseLedger, massMargin] = evaluate(candidate)
        caseLedger = run(candidate);
        massMargin = fuelBudget(ac, mission, candidate, caseLedger) - caseLedger.dispatchFuel;
    end

    function below = isBelowClosure(candidate)
        [~, candidateMargin] = evaluate(candidate);
        below = candidateMargin < 0;
    end
end

function budget = fuelBudget(ac, mission, weight, ledger)
budget = min(weight - ac.emptyInstalled - mission.payload - ledger.batteryLb, ac.fuelCapacity);
end

function row = missionRow(name, ac, mission, weight, ledger, status)
row = struct('Case', name, 'Aircraft', ac.name, 'Cruise_nmi', mission.distance, ...
    'Cruise_KTAS', mission.ktas, 'Cruise_altitude_ft_ISA', mission.altitude, ...
    'Reserve_min', mission.reserveMin, 'Reserve_KTAS', mission.reserveKtas, ...
    'Reserve_altitude_ft_ISA', mission.reserveAlt, 'Payload_lb_including_crew', mission.payload, ...
    'Evaluation_weight_lb', weight, 'First_landing_trip_fuel_lb', ledger.tripFuel, ...
    'Dispatch_fuel_lb', ledger.dispatchFuel, 'Dispatch_minus_trip_fuel_lb', ledger.dispatchFuel - ledger.tripFuel, ...
    'Dispatch_fuel_US_gal_at_6p7_lb_per_gal', ledger.dispatchFuel / 6.7, ...
    'Fuel_lb_per_cruise_nmi', ledger.dispatchFuel / mission.distance, ...
    'Average_cruise_fuel_lb_hr', ledger.cruiseFuel / (mission.distance / mission.ktas), ...
    'Charge_fuel_already_in_total_lb', ledger.chargeFuel, ...
    'Installed_battery_lb', ledger.batteryLb, 'Battery_nameplate_kWh', ledger.nameplate, ...
    'Departure_SOC_pct', 100 * ledger.departureSoc, 'Min_SOC_pct', 100 * ledger.minSoc, ...
    'Arrival_SOC_pct', 100 * ledger.endSoc, ...
    'Fuel_mass_budget_at_evaluation_weight_lb', fuelBudget(ac, mission, weight, ledger), 'Status', status);
end

function trace = phaseTable(name, aircraftName, ledger, cfg)
n = numel(ledger.phase);
soc = NaN(n, 1);
if ledger.nameplate > 0
    retained = ledger.nameplate * cfg.analysis_design.capacity_retention;
    soc = 100 * (ledger.departureSoc - cumsum(ledger.draw - ledger.stored) / retained);
end
trace = table(repmat(name,n,1), repmat(aircraftName,n,1), ledger.phase, ...
    double((1:n)' >= ledger.reserveStart), ledger.fuel, ledger.draw, ledger.stored, soc, ...
    'VariableNames', {'Case','Aircraft','Phase','After_first_approach','Fuel_lb', ...
    'Battery_draw_kwh','Stored_charge_kwh','Battery_end_SOC_pct'});
end

function value = bisect(low, high, predicate)
assert(predicate(low) && ~predicate(high), 'The search interval does not bracket the target.');
for i = 1:45
    mid = (low + high) / 2;
    if predicate(mid)
        low = mid;
    else
        high = mid;
    end
end
value = (low + high) / 2;
end

function result = performanceChecks(concept, caravan, mission, ledger, cfg, ref, c)
aero = cfg.aerodynamics;
cleanCL = aero.CLmax_clean - aero.CL_stall_margin;
climbSeaLevel = climbCondition(concept, concept.maxWeight, 0, 0, 0, cleanCL, 1) * 60;
climbAltitude = climbCondition(concept, concept.maxWeight, mission.altitude, 0, 0, cleanCL, 1) * 60;
takeoffCd0 = aero.delta_CD0_flaps_takeoff + aero.delta_CD0_propeller_stopped;
takeoffCL = aero.CLmax_takeoff - aero.CL_stall_margin;
engines = cfg.propulsion.n_engines;
climbOEI = climbCondition(concept, concept.maxWeight, 0, takeoffCd0, aero.delta_e_flaps_takeoff, ...
    takeoffCL, (engines - 1) / engines) * 60;
[takeoff, liftoff] = waterTakeoff(concept, cfg, 0.10, c);
landing = landingDistance(concept, aero.CLmax_landing, 0.15, c);
landLanding = landingDistance(concept, aero.CLmax_landing, 0.35, c);
[~, ~, cruiseHp] = speedScreen(concept, mission.ktas, mission.altitude, c);
caravanClimb = climbCondition(caravan, caravan.maxWeight, 0, 0, 0, Inf, 1) * 60;
caravanSpeed = bisect(150, 220, @(speed) hasThrustMargin(caravan, speed, mission.altitude, c));

req = cfg.aircraft_requirements;
weightBuildup = concept.emptyInstalled + ledger.batteryLb + mission.payload + ledger.dispatchFuel;
rows = {
    'Wingspan', 'ft', req.maximum_wingspan_ft, concept.span, ref.wing_span_ft, 'OpenVSP projected span / Textron';
    'Design takeoff weight', 'lb', req.maximum_certificated_takeoff_weight_exclusive_lbf, ...
        concept.maxWeight, ref.MTOW_lbf, 'Design point / Textron MTOW';
    'Fuel-inclusive weight buildup', 'lb', concept.maxWeight, weightBuildup, NaN, ...
        'Includes installed battery, full payload and reserve';
    'Cruise shaft power at 180 KTAS and 10000 ft ISA', 'shp', availableHp(concept, mission.altitude), ...
        cruiseHp, NaN, 'Before recharge; add 42.35 shp for 30 kW DC';
    'Published maximum cruise speed', 'KTAS', req.minimum_cruise_ktas, NaN, ref.max_cruise_KTAS, 'Textron';
    'Best climb at sea level', 'ft/min', 2000, climbSeaLevel, ref.max_climb_fpm, 'Screen / published maximum';
    'Best climb at 10000 ft ISA', 'ft/min', 500, climbAltitude, NaN, 'Concept 1 flat-lapse assumption';
    'OEI climb at sea level', 'ft/min', 450, climbOEI, NaN, 'Half turbine rating and stopped-prop drag';
    'Water takeoff over 50 ft', 'ft', 2000, takeoff, ref.water_takeoff_distance_ft, ...
        'Concept 1 screen / Textron distance; obstacle basis corroborated by Wipaire';
    'Water landing to stop', 'ft', 2000, landing, ref.water_landing_distance_ft, ...
        'Concept 1 from 50 ft; comparator obstacle basis unconfirmed';
    'Land landing over 50 ft', 'ft', 2000, landLanding, NaN, 'Concept 1 braking proxy';
    'Concept 1 water liftoff speed', 'KTAS', NaN, liftoff, NaN, '1.10 times modeled stall speed';
    'Caravan model power-balance speed at 10000 ft', 'KTAS', NaN, NaN, caravanSpeed, ...
        'Compare with published 164 KTAS; brochure test altitude unspecified';
    'Caravan model best climb at sea level', 'ft/min', NaN, NaN, caravanClimb, ...
        'Compare with published 1212 ft/min; independent calibration required'};
result = cell2table(rows, 'VariableNames', ...
    {'Metric','Unit','Concept_1_limit','Concept_1_prediction','Cessna_208B_EX','Basis'});
end

function flag = hasThrustMargin(ac, ktas, altitude, c)
[drag, thrust] = speedScreen(ac, ktas, altitude, c);
flag = drag < thrust;
end

function [drag, thrust, requiredHp] = speedScreen(ac, ktas, altitude, c)
speed = ktas * c.fpsPerKnot;
thrust = availableHp(ac, altitude) * ac.etaCruise * 550 ./ speed;
drag = dragForce(ac, ac.maxWeight, altitude, speed, 0, 0);
requiredHp = drag .* speed / (550 * ac.etaCruise);
end

function result = fuelSensitivity(concept, mission, base, cfg, c)
labels = ["Baseline"; "Clean CD0 -10%"; "Clean CD0 +10%"; "Turbine BSFC -10%"; ...
    "Turbine BSFC +10%"; "Clean CD0 and BSFC +10%"; "Cruise at 165 KTAS"; "Cruise at 150 KTAS"];
cd0Factor = [1; 0.9; 1.1; 1; 1; 1.1; 1; 1];
bsfcFactor = [1; 1; 1; 0.9; 1.1; 1.1; 1; 1];
speeds = [repmat(mission.ktas, 6, 1); 165; 150];
fuel = zeros(size(speeds));
margin = zeros(size(speeds));
for i = 1:numel(speeds)
    variant = concept;
    variant.cd0 = concept.cd0 * cd0Factor(i);
    variant.bsfc = concept.bsfc * bsfcFactor(i);
    profile = mission;
    profile.ktas = speeds(i);
    ledger = conceptMission(variant, concept.maxWeight, profile, cfg, c);
    fuel(i) = ledger.dispatchFuel;
    margin(i) = fuelBudget(concept, mission, concept.maxWeight, ledger) - fuel(i);
end
result = table(labels, speeds, mission.distance ./ speeds, fuel, fuel - base.dispatchFuel, margin, ...
    'VariableNames', {'Variable','Cruise_KTAS','Cruise_hours','Dispatch_fuel_lb','Delta_fuel_lb', ...
    'Weight_buildup_margin_lb'});
end

function result = groundSensitivity(caravan, mission, conceptLedger, cfg, c)
factors = (0:0.25:1)';
fuel = zeros(size(factors));
for i = 1:numel(factors)
    factor = factors(i);
    row = dispatchCase(caravan, mission, @(w) caravanMission(caravan, w, mission, cfg, c, factor), ...
        "Caravan ground proxy sensitivity");
    fuel(i) = row.Dispatch_fuel_lb;
end
conceptFuel = repmat(conceptLedger.dispatchFuel, size(factors));
result = table(100*factors, fuel, conceptFuel, fuel - conceptFuel, ...
    'VariableNames', {'Caravan_ground_proxy_pct','Caravan_dispatch_fuel_lb', ...
    'Concept_1_dispatch_fuel_lb','Caravan_minus_Concept_1_lb'});
end

function result = cruiseCurves(concept, caravan, altitude, c)
speed = (115:210)';
result = [aircraftCurve(concept); aircraftCurve(caravan)];

    function trace = aircraftCurve(ac)
        [drag, thrust, hp] = speedScreen(ac, speed, altitude, c);
        trace = table(repmat(ac.name, size(speed)), speed, drag, thrust, hp, hp*ac.bsfc, ...
            'VariableNames', {'Aircraft','KTAS','Thrust_required_lbf','Thrust_available_lbf', ...
            'Shaft_required_shp','Fuel_flow_lb_hr'});
    end
end

function result = earlyReturn(concept, design, cfg, c)
delays = [0; 10; Inf];
rating = cfg.analysis_design.electric_rating_hp;
battery = pack(cfg, c);
approach = electricPath(concept, concept.maxWeight, cfg, c, false, Inf);
takeoffDraw = design.draw(1);
electric = zeros(size(delays));
turbine = zeros(size(delays));
draw = zeros(size(delays));
soc = zeros(size(delays));
for i = 1:numel(delays)
    balk = electricPath(concept, concept.maxWeight, cfg, c, true, delays(i));
    electric(i) = balk.electricHp;
    turbine(i) = balk.turbineHp;
    draw(i) = balk.draw;
    soc(i) = 100 * (design.departureSoc - (takeoffDraw + approach.draw + balk.draw) / battery.retained);
end
onesCol = ones(size(delays));
result = table(delays, electric, turbine, draw, 0.95*rating*onesCol, rating*onesCol, ...
    battery.busKw*electric/rating, battery.busKw*onesCol, soc, 'VariableNames', ...
    {'Assist_delay_s','Electric_demand_shp','Turbine_demand_shp','Electric_draw_kWh', ...
    'Electric_command_cap_shp','Installed_motor_rating_shp','Peak_battery_demand_kw', ...
    'Battery_discharge_limit_kw','Post_balk_SOC_if_power_delivered_pct'});
end

function result = verifyArchive(conceptDir, concept, ledger)
folder = fullfile(conceptDir, "results");
archive = readtable(fullfile(folder, "OpenVSP_mission_summary.csv"), 'TextType', 'string');
point = readtable(fullfile(folder, "OpenVSP_design_point.csv"), 'TextType', 'string');
segments = readtable(fullfile(folder, "OpenVSP_mission_segments.csv"), 'TextType', 'string');
assert(isequal(ledger.phase, string(segments.Phase)), 'Archived mission phase names or order differ.');
metrics = ["Concept 1 clean CD0"; "Concept 1 design dispatch fuel, lb"; ...
    "Concept 1 recharge fuel, lb"; "Concept 1 pack nameplate, kWh"; ...
    "Concept 1 minimum SOC, percentage points"; ledger.phase + " fuel, lb"];
actual = [concept.cd0; ledger.dispatchFuel; ledger.chargeFuel; ledger.nameplate; ...
    100*ledger.minSoc; ledger.fuel];
expected = [point.CD0(1); archive.MissionFuel_lbf(1); archive.ChargingFuel_lbf(1); ...
    archive.NameplatePack_kWh(1); archive.MinSOC_percent(1); segments.Fuel_lbf];
tolerance = [1e-6; 0.3; 0.1; 0.01; 0.05; repmat(0.2, numel(ledger.fuel), 1)];
difference = actual - expected;
bad = find(abs(difference) > tolerance | ~isfinite(difference), 1);
if ~isempty(bad)
    error('CoDR:ArchiveMismatch', 'Archive check failed for %s. Difference %.6g, tolerance %.6g.', ...
        metrics(bad), difference(bad), tolerance(bad));
end
result = table(metrics, actual, expected, difference, tolerance, 'VariableNames', ...
    {'Metric','MATLAB_port_value','Archived_MATLAB_value','Difference','Tolerance'});
end

function result = waterSensitivity(concept, cfg, c)
clmax = cfg.aerodynamics.CLmax_landing;
labels = ["Water takeoff resistance coefficient, maximum at 2000 ft"; ...
    "Water landing deceleration coefficient, minimum at 2000 ft"; ...
    "Landing CLmax, minimum at 2000 ft water landing"];
nominal = [0.10; 0.15; clmax];
thresholds = [
    bisect(0.1, 0.3, @(mu) waterTakeoff(concept, cfg, mu, c) <= 2000);
    bisect(0.05, 0.15, @(mu) landingDistance(concept, clmax, mu, c) > 2000);
    bisect(1.5, clmax, @(cl) landingDistance(concept, cl, 0.15, c) > 2000)];
result = table(labels, nominal, thresholds, 'VariableNames', {'Parameter','Nominal','Threshold'});
end

function [distance, liftoffKtas] = waterTakeoff(ac, cfg, mu, c)
% Constant acceleration over the water run and a circular transition to 50 ft.
aero = cfg.aerodynamics;
loading = ac.maxWeight / ac.area;
clmax = aero.CLmax_takeoff;
cd0 = ac.cd0 + aero.delta_CD0_flaps_takeoff;
k = inducedFactor(ac, aero.delta_e_flaps_takeoff);
stall = sqrt(2 * loading / (density(0) * clmax));
liftoff = 1.10 * stall;
liftoffKtas = liftoff / c.fpsPerKnot;
avgSpeed = 0.7 * liftoff;
liftCl = clmax / 1.10^2;
thrustTimesSpeed = 550 * cfg.propulsion.eta_p_takeoff * cfg.analysis_design.electric_rating_hp;
qByLoading = 0.5 * density(0) * avgSpeed^2 / loading;
accel = thrustTimesSpeed / (ac.maxWeight * avgSpeed) ...
    - qByLoading * (cd0 + k * liftCl^2) - mu * (1 - qByLoading * liftCl);
if accel <= 0
    distance = Inf;
    return
end
run = liftoff^2 / (2 * c.g * accel);
transition = 1.15 * stall;
cl = loading / (0.5 * density(0) * transition^2);
sine = thrustTimesSpeed / (ac.maxWeight * transition) - (cd0 + k * cl^2) / cl;
if sine <= 1e-3
    distance = Inf;
    return
end
angle = asin(min(sine, 0.99));
radius = transition^2 / (0.2 * c.g);
height = radius * (1 - cos(angle));
if height < 50
    airDistance = radius * sin(angle) + (50 - height) / tan(angle);
else
    airDistance = sqrt(2 * radius * 50 - 50^2);
end
distance = run + airDistance;
end

function distance = landingDistance(ac, clmax, mu, c)
stall = sqrt(2 * ac.maxWeight / (ac.area * density(0) * clmax));
angle = deg2rad(3);
radius = (1.23 * stall)^2 / (0.2 * c.g);
approach = (50 - radius * (1 - cos(angle))) / tan(angle);
touchdown = 1.15 * stall;
distance = approach + radius * sin(angle) + touchdown^2 / (2 * c.g * mu) + 2 * touchdown;
end
