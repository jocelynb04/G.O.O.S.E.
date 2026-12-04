"""Reproduce the THW5 screening methods and compare matched missions."""

import argparse
import csv
import hashlib
import json
from dataclasses import dataclass, replace
from functools import partial
from math import asin, atan, ceil, cos, exp, isclose, pi, radians, sin, sqrt, tan
from pathlib import Path


HERE = Path(__file__).resolve().parent
CONCEPT = HERE.parent / "Jason_Edits"
CARAVAN = HERE.parents[1] / "Cessna_208"
FPS_PER_KNOT = 6076.115 / 3600
KW_PER_HP = 0.745699872
LB_PER_KG = 2.20462262
G = 32.174


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def read_csv(path):
    with path.open(encoding="utf-8-sig", newline="") as handle:
        return list(csv.DictReader(handle))


def write_csv(path, rows):
    with path.open("w", encoding="utf-8", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=rows[0])
        writer.writeheader()
        writer.writerows(rows)


def pressure_ratio(altitude_ft):
    temperature_ratio = 1 - 0.0065 * altitude_ft * 0.3048 / 288.15
    return temperature_ratio ** (9.80665 / (287.05287 * 0.0065))


def density(altitude_ft):
    temperature = 288.15 - 0.0065 * altitude_ft * 0.3048
    return 101325 * pressure_ratio(altitude_ft) / (287.05287 * temperature) * 0.3048**3 / 14.5939029


@dataclass(frozen=True)
class Aircraft:
    name: str
    area: float
    span: float
    ar: float
    cd0: float
    rated_hp: float
    bsfc: float
    eta_cruise: float
    eta_climb: float
    eta_loiter: float
    lapse_exponent: float
    max_weight: float
    empty_and_installed_lb: float
    fuel_capacity_lb: float

    @property
    def oswald(self):
        return 1.78 * (1 - 0.045 * self.ar**0.68) - 0.64

    def induced_factor(self, delta_e=0):
        return 1 / (pi * self.ar * (self.oswald + delta_e))

    def available_hp(self, altitude_ft):
        return self.rated_hp * (density(altitude_ft) / density(0)) ** self.lapse_exponent

    def drag(self, weight_lb, altitude_ft, speed_fps, delta_cd0=0, delta_e=0):
        qs = 0.5 * density(altitude_ft) * speed_fps**2 * self.area
        return qs * (self.cd0 + delta_cd0) + self.induced_factor(delta_e) * weight_lb**2 / qs


def load_inputs():
    path = CONCEPT / "Concept1_requirements.json"
    cfg = read_json(path if path.exists() else CONCEPT / "Concept1_requirements_template.json")
    d = cfg["analysis_design"]
    g = cfg["geometry"]
    prop = cfg["propulsion"]
    geometry = g["openvsp"]
    source = CONCEPT / Path(geometry["source_file"].replace("\\", "/")).name
    digest = hashlib.sha256(source.read_bytes().replace(b"\r\n", b"\n")).hexdigest()
    assert digest == geometry["source_sha256"], "Refresh the Concept 1 OpenVSP geometry summary"
    wet = sum(area for name, area in geometry["wetted_areas_ft2"].items() if name != "Propellers")
    breakdown = {row["names"]: float(row["values"]) for row in
                 read_csv(CONCEPT / "results" / "OpenVSP_weight_breakdown.csv")}
    bare_motor = d["electric_rating_hp"] * KW_PER_HP / prop["motor_specific_power_kW_kg"] * LB_PER_KG
    old_allowance = bare_motor * (cfg["weights"]["concept1"]["motor_installation_factor"] - 1)
    installed = breakdown["total"] - old_allowance + d["hybrid_installation_allowance_lbf"]
    concept = Aircraft(
        "Concept 1", g["reference_area_ft2"], g["reference_span_ft"], g["AR"],
        cfg["aerodynamics"]["Cfe"] * d["skin_friction_factor"] * wet / g["reference_area_ft2"],
        d["turbine_rating_hp"], prop["turboprop_BSFC_lb_per_hp_hr"], prop["eta_p_cruise"],
        prop["eta_p_climb"], prop["eta_p_loiter"], 0, d["takeoff_weight_lbf"], installed, float("inf"),
    )

    c = read_json(CARAVAN / "config" / "GrandCaravanEX_requirements_IHW3.json")
    ref = c["reference_aircraft"]["published"]
    g = c["geometry"]
    prop = c["propulsion"]
    area, span, taper = ref["wing_area_ft2"], ref["wing_span_ft"], g["taper_ratio"]
    f = g["fuselage"]
    chord = 2 * area / (span * (1 + taper))
    mac = (2 / 3) * chord * (1 + taper + taper**2) / (1 + taper)
    width, height = f["width_ft"], f["height_ft"]
    covered = chord * width * (1 - (1 - taper) * width / (2 * span))
    htail, vtail = g["horizontal_tail"], g["vertical_tail"]
    sh = htail["volume_coefficient"] * area * mac / htail["arm_ft"]
    sv = vtail["volume_coefficient"] * area * span / vtail["arm_ft"]
    tc_wing = (g["thickness_ratio_root"] + g["thickness_ratio_tip"]) / 2
    fuselage_wet = 1.7 * (
        (width + height) * (f["nose_length_ft"] / 2 + f["constant_length_ft"])
        + (width + height + f["tailcone_end_width_ft"] + f["tailcone_end_height_ft"])
        * f["tailcone_length_ft"] / 2
    )
    wet = (area - covered) * (1.977 + 0.52 * tc_wing) + fuselage_wet
    wet += sh * (1.977 + 0.52 * htail["thickness_ratio"])
    wet += sv * (1.977 + 0.52 * vtail["thickness_ratio"])
    cd0 = c["aerodynamics"]["Cfe"] * wet / area + c["caravan"]["float_drag_increment_assumed"]
    caravan = Aircraft(
        "Cessna 208B EX Amphibian", area, span, span**2 / area, cd0, ref["engine_shp"],
        prop["BSFC_lb_per_hp_hr"], prop["eta_p_cruise"], prop["eta_p_climb"], prop["eta_p_loiter"],
        0.65, ref["MTOW_lbf"], ref["basic_empty_weight_lbf"], ref["usable_fuel_lbf"],
    )
    return cfg, concept, caravan, ref


@dataclass(frozen=True)
class Mission:
    cruise_nmi: float
    cruise_ktas: float
    cruise_ft: float
    reserve_min: float
    reserve_ktas: float
    reserve_ft: float
    payload_lb: float
    climb_steps: int
    cruise_steps: int

    @property
    def cruise_hours(self):
        return self.cruise_nmi / self.cruise_ktas


def design_mission(cfg):
    profile = cfg["missions"]["std_mission"]
    segments = {segment["type"]: segment for segment in profile["segments"]}
    cruise, loiter = segments["cruise"], segments["loiter"]
    rfp = cfg["aircraft_requirements"]
    payload = (rfp["passengers"] + rfp["pilots"]) * rfp["occupant_weight_lb"]
    payload += rfp["passengers"] * rfp["passenger_baggage_lb_each"]
    return Mission(cruise["distance_nm"], cruise["ktas"], cruise["alt_ft"], loiter["time_min"],
                   loiter["ktas"], loiter["alt_ft"], payload, profile["climb_segments"],
                   profile["cruise_segments"])


def climb_condition(aircraft, weight, altitude, delta_cd0=0, delta_e=0, cl_limit=float("inf"),
                    available_fraction=1):
    cd0 = aircraft.cd0 + delta_cd0
    k = aircraft.induced_factor(delta_e)
    cl = min(sqrt(3 * cd0 / k), cl_limit)
    speed = sqrt(2 * weight / (density(altitude) * aircraft.area * cl))
    drag = weight * (cd0 + k * cl**2) / cl
    shaft = aircraft.available_hp(altitude) * available_fraction
    return (550 * aircraft.eta_climb * shaft - drag * speed) / weight, shaft, speed


def climb(aircraft, weight, start, finish, steps):
    band = (finish - start) / steps
    for i in range(steps):
        roc, hp, _ = climb_condition(aircraft, weight, start + (i + 0.5) * band)
        if roc <= 0:
            raise ValueError(f"{aircraft.name} cannot climb at the modeled weight")
        weight -= aircraft.bsfc * hp * band / roc / 3600
    return weight


def cruise(aircraft, weight, mission):
    speed = mission.cruise_ktas * FPS_PER_KNOT
    distance = mission.cruise_nmi * 1.15077945 / mission.cruise_steps
    for _ in range(mission.cruise_steps):
        drag = aircraft.drag(weight, mission.cruise_ft, speed)
        weight *= exp(-distance * aircraft.bsfc * drag / (375 * aircraft.eta_cruise * weight))
    return weight


def loiter(aircraft, weight, mission):
    speed = mission.reserve_ktas * FPS_PER_KNOT
    drag = aircraft.drag(weight, mission.reserve_ft, speed)
    return weight * exp(-mission.reserve_min / 60 * speed * aircraft.bsfc * drag /
                        (550 * aircraft.eta_loiter * weight))


@dataclass(frozen=True)
class ElectricPath:
    draw_kwh: float
    electric_hp: float
    turbine_hp: float
    fuel_lb: float


def electric_path(aircraft, weight, cfg, is_balk=False, delay=float("inf")):
    profile = cfg["missions"]["std_mission"]["electric_final_approach"]
    prop, aero, design = cfg["propulsion"], cfg["aerodynamics"], cfg["analysis_design"]
    speed = profile["ktas"] * 6076.11549 / 3600
    if is_balk:
        start, finish = profile["end_alt_ft"], profile["start_alt_ft"]
        angle, eta, flap = atan(0.03), prop["eta_p_takeoff"], "landing"
    else:
        start, finish = profile["start_alt_ft"], profile["end_alt_ft"]
        angle, eta, flap = radians(profile["flight_path_angle_deg"]), prop["eta_p_landing"], "takeoff"
    vertical = speed * sin(angle)
    duration = (finish - start) / vertical
    n = ceil(duration / profile["time_step_s"])
    edges = sorted({duration * k / n for k in range(n + 1)} | {min(delay, duration)})
    cap = 0.95 * design["electric_rating_hp"]
    bus_eff = prop["eta_motor"] * prop["eta_inverter"] * prop["eta_gearbox"]
    draw = fuel = electric_peak = turbine_peak = 0.0
    for before, after in zip(edges, edges[1:]):
        midpoint = (before + after) / 2
        altitude = start + vertical * midpoint
        lift = weight * cos(angle)
        cl = lift / (0.5 * density(altitude) * speed**2 * aircraft.area)
        if cl > aero[f"CLmax_{flap}"] - aero["CL_stall_margin"]:
            raise ValueError("Electric flight path exceeds the modeled lift margin")
        drag = aircraft.drag(lift, altitude, speed, aero[f"delta_CD0_flaps_{flap}"],
                             aero[f"delta_e_flaps_{flap}"])
        demand = max(0, (drag * speed + weight * vertical) / (550 * eta))
        turbine = max(0, demand - cap) if midpoint >= delay else 0
        electric = demand - turbine
        hours = (after - before) / 3600
        draw += electric * hours * KW_PER_HP / bus_eff
        fuel += turbine * hours * aircraft.bsfc
        electric_peak, turbine_peak = max(electric_peak, electric), max(turbine_peak, turbine)
    return ElectricPath(draw, electric_peak, turbine_peak, fuel)


@dataclass
class Ledger:
    phases: list
    reserve_start: int
    trip_fuel_lb: float
    cruise_fuel_lb: float
    battery_lb: float = 0
    nameplate_kwh: float = 0
    charge_fuel_lb: float = 0
    departure_soc: float = 0
    min_soc: float = 0
    end_soc: float = 0

    @property
    def dispatch_fuel_lb(self):
        return sum(p[1] for p in self.phases)


def pack(cfg):
    prop, design = cfg["propulsion"], cfg["analysis_design"]
    bus_eff = prop["eta_motor"] * prop["eta_inverter"] * prop["eta_gearbox"]
    takeoff_hp = design["electric_rating_hp"]
    takeoff_bus_kw = takeoff_hp * KW_PER_HP / bus_eff
    retained_kwh = takeoff_bus_kw / design["discharge_C"]
    nameplate_kwh = retained_kwh / design["capacity_retention"]
    battery_lb = nameplate_kwh * 1000 / design["pack_Wh_kg"] * LB_PER_KG
    return battery_lb, retained_kwh, nameplate_kwh, takeoff_bus_kw


def recharge(aircraft, weight, altitude, ktas, prop_eff, deficit, hours, retained_kwh):
    speed = ktas * FPS_PER_KNOT
    cruise_hp = aircraft.drag(weight, altitude, speed) * speed / (550 * prop_eff)
    dc_headroom_kw = max(0, aircraft.available_hp(altitude) - cruise_hp) * KW_PER_HP * 0.95
    stored = min(deficit, min(30, retained_kwh, dc_headroom_kw) * hours * 0.95)
    return stored, aircraft.bsfc * stored / (0.95**2 * KW_PER_HP)


def concept1_mission(aircraft, weight, mission, cfg):
    profile = cfg["missions"]["std_mission"]
    transition = profile["electric_final_approach"]["start_alt_ft"]
    takeoff = profile["segments"][0]
    battery_lb, capacity, nameplate, takeoff_kw = pack(cfg)
    takeoff_draw = takeoff_kw * takeoff["time_min"] / 60
    cruise_start = climb(aircraft, weight, 0, mission.cruise_ft, mission.climb_steps)
    cruise_end_before_charge = cruise(aircraft, cruise_start, mission)
    departure_deficit = 0
    for _ in range(20):
        cruise_stored, cruise_charge_fuel = recharge(
            aircraft, cruise_start, mission.cruise_ft, mission.cruise_ktas, aircraft.eta_cruise,
            departure_deficit + takeoff_draw, mission.cruise_hours, capacity)
        cruise_end = cruise_end_before_charge - cruise_charge_fuel
        first_approach_weight = 0.992 * cruise_end
        approach = electric_path(aircraft, first_approach_weight, cfg)
        balk = electric_path(aircraft, first_approach_weight, cfg, is_balk=True,
                             delay=cfg["analysis_design"]["assist_delay_seconds"])
        after_balk = departure_deficit + takeoff_draw - cruise_stored + approach.draw_kwh + balk.draw_kwh
        reserve_start = climb(aircraft, first_approach_weight - balk.fuel_lb, transition,
                              mission.reserve_ft, mission.climb_steps)
        loiter_end = loiter(aircraft, reserve_start, mission)
        reserve_stored, reserve_charge_fuel = recharge(
            aircraft, reserve_start, mission.reserve_ft, mission.reserve_ktas, aircraft.eta_loiter,
            after_balk, mission.reserve_min / 60, capacity)
        final_descent_start = loiter_end - reserve_charge_fuel
        landing_weight = 0.992 * final_descent_start
        final = electric_path(aircraft, landing_weight, cfg)
        arrival_deficit = after_balk - reserve_stored + final.draw_kwh
        if abs(departure_deficit - arrival_deficit) < 1e-8:
            break
        departure_deficit = arrival_deficit
    else:
        raise ValueError("Repeat-mission charge balance did not converge")

    phases = [
        ("Water takeoff", 0, takeoff_draw, 0),
        ("Initial turboprop climb", weight - cruise_start, 0, 0),
        ("Cruise with recharge", cruise_start - cruise_end, 0, cruise_stored),
        ("Descent to 500 ft", cruise_end - first_approach_weight, 0, 0),
        ("Electric approach", 0, approach.draw_kwh, 0),
        ("Balked landing", balk.fuel_lb, balk.draw_kwh, 0),
        ("Turboprop climb to reserve", first_approach_weight - balk.fuel_lb - reserve_start, 0, 0),
        ("IFR reserve loiter with recharge", reserve_start - final_descent_start, 0, reserve_stored),
        ("Descent to final approach", final_descent_start - landing_weight, 0, 0),
        ("Electric final approach", 0, final.draw_kwh, 0),
        ("Water landing run", 0, 0, 0),
    ]
    cumulative, highest = departure_deficit, departure_deficit
    for _, _, draw, charge in phases:
        cumulative += draw - charge
        highest = max(highest, cumulative)
    assert isclose(sum(p[1] for p in phases), weight - landing_weight, abs_tol=1e-7)
    assert isclose(cumulative, departure_deficit, abs_tol=1e-7)
    assert highest <= 0.8 * capacity
    assert max(approach.electric_hp, balk.electric_hp, final.electric_hp) <= cfg["analysis_design"]["electric_rating_hp"]
    return Ledger(phases, 5, weight - first_approach_weight, cruise_start - cruise_end,
                  battery_lb, nameplate, cruise_charge_fuel + reserve_charge_fuel,
                  1 - departure_deficit / capacity, 1 - highest / capacity, 1 - cumulative / capacity)


def caravan_mission(aircraft, weight, mission, cfg, ground_proxy_factor=1.0):
    # From the THW5 Caravan run_mission_L2. The first descent and reserve
    # climb absorb the conventional missed-approach transition at 500 ft.
    transition = cfg["missions"]["std_mission"]["electric_final_approach"]["start_alt_ft"]
    liftoff = (1 - 0.016 * ground_proxy_factor) * weight
    cruise_start = climb(aircraft, liftoff, 0, mission.cruise_ft, mission.climb_steps)
    cruise_end = cruise(aircraft, cruise_start, mission)
    descent_end = 0.992 * cruise_end
    reserve_start = climb(aircraft, descent_end, transition, mission.reserve_ft, mission.climb_steps)
    reserve_end = loiter(aircraft, reserve_start, mission)
    landing_start = 0.992 * reserve_end
    landing_fraction = 1 - 0.008 * ground_proxy_factor
    final_weight = landing_fraction * landing_start
    phases = [
        ("Start, taxi and takeoff proxy", weight - liftoff, 0, 0),
        ("Initial climb", liftoff - cruise_start, 0, 0),
        ("Cruise", cruise_start - cruise_end, 0, 0),
        ("Descent to 500 ft", cruise_end - descent_end, 0, 0),
        ("Missed approach and climb to reserve proxy", descent_end - reserve_start, 0, 0),
        ("IFR reserve loiter", reserve_start - reserve_end, 0, 0),
        ("Final descent", reserve_end - landing_start, 0, 0),
        ("Landing proxy", landing_start - final_weight, 0, 0),
    ]
    assert isclose(sum(p[1] for p in phases), weight - final_weight, abs_tol=1e-7)
    return Ledger(phases, 4, weight - landing_fraction * descent_end, cruise_start - cruise_end)


def bisect(low, high, is_feasible):
    assert is_feasible(low) and not is_feasible(high)
    for _ in range(45):
        mid = (low + high) / 2
        if is_feasible(mid):
            low = mid
        else:
            high = mid
    return (low + high) / 2


def dispatch_case(aircraft, mission, run, cfg, name):
    def evaluate(weight):
        ledger = run(aircraft, weight, mission, cfg)
        available = min(weight - aircraft.empty_and_installed_lb - mission.payload_lb - ledger.battery_lb,
                        aircraft.fuel_capacity_lb)
        return ledger, available - ledger.dispatch_fuel_lb

    top = aircraft.max_weight
    ledger, margin = evaluate(top)
    weight = top
    status = "Fuel budget exceeded at design weight limit"
    if margin >= 0:
        weight = bisect(aircraft.empty_and_installed_lb + mission.payload_lb, top,
                        lambda candidate: evaluate(candidate)[1] < 0)
        ledger, margin = evaluate(weight)
        status = "Fuel mass closes"
    return mission_row(name, aircraft, mission, weight, ledger, status), ledger


def mission_row(case, aircraft, mission, weight, ledger, status):
    return {
        "Case": case, "Aircraft": aircraft.name, "Cruise_nmi": mission.cruise_nmi,
        "Cruise_KTAS": mission.cruise_ktas, "Cruise_altitude_ft_ISA": mission.cruise_ft,
        "Reserve_min": mission.reserve_min, "Reserve_KTAS": mission.reserve_ktas,
        "Reserve_altitude_ft_ISA": mission.reserve_ft, "Payload_lb_including_crew": mission.payload_lb,
        "Evaluation_weight_lb": weight, "First_landing_trip_fuel_lb": ledger.trip_fuel_lb,
        "Dispatch_fuel_lb": ledger.dispatch_fuel_lb, "Dispatch_minus_trip_fuel_lb":
        ledger.dispatch_fuel_lb - ledger.trip_fuel_lb, "Dispatch_fuel_US_gal_at_6p7_lb_per_gal":
        ledger.dispatch_fuel_lb / 6.7, "Fuel_lb_per_cruise_nmi":
        ledger.dispatch_fuel_lb / mission.cruise_nmi, "Average_cruise_fuel_lb_hr":
        ledger.cruise_fuel_lb / mission.cruise_hours, "Charge_fuel_already_in_total_lb": ledger.charge_fuel_lb,
        "Installed_battery_lb": ledger.battery_lb, "Battery_nameplate_kWh": ledger.nameplate_kwh,
        "Departure_SOC_pct": 100 * ledger.departure_soc if ledger.battery_lb else None,
        "Min_SOC_pct": 100 * ledger.min_soc if ledger.battery_lb else None,
        "Arrival_SOC_pct": 100 * ledger.end_soc if ledger.battery_lb else None,
        "Fuel_mass_budget_at_evaluation_weight_lb": min(
            weight - aircraft.empty_and_installed_lb - mission.payload_lb - ledger.battery_lb,
            aircraft.fuel_capacity_lb), "Status": status,
    }


def water_takeoff(aircraft, cfg, mu=0.10):
    # Same constant-acceleration and 50-ft transition as the THW5 constraint.
    a, p = cfg["aerodynamics"], cfg["propulsion"]
    loading = aircraft.max_weight / aircraft.area
    clmax = a["CLmax_takeoff"]
    polar = aircraft.cd0 + a["delta_CD0_flaps_takeoff"]
    k = aircraft.induced_factor(a["delta_e_flaps_takeoff"])
    stall = sqrt(2 * loading / (density(0) * clmax))
    liftoff = 1.10 * stall
    avg_speed = 0.7 * liftoff
    lift_cl = clmax / 1.10**2
    thrust_times_speed = 550 * p["eta_p_takeoff"] * cfg["analysis_design"]["electric_rating_hp"]
    q_by_loading = 0.5 * density(0) * avg_speed**2 / loading
    acceleration = thrust_times_speed / (aircraft.max_weight * avg_speed)
    acceleration -= q_by_loading * (polar + k * lift_cl**2) + mu * (1 - q_by_loading * lift_cl)
    if acceleration <= 0:
        return float("inf"), liftoff / FPS_PER_KNOT
    run = liftoff**2 / (2 * G * acceleration)
    transition = 1.15 * stall
    cl = loading / (0.5 * density(0) * transition**2)
    climb_sine = thrust_times_speed / (aircraft.max_weight * transition) - (polar + k * cl**2) / cl
    if climb_sine <= 1e-3:
        return float("inf"), liftoff / FPS_PER_KNOT
    angle = asin(min(climb_sine, 0.99))
    radius = transition**2 / (0.2 * G)
    height = radius * (1 - cos(angle))
    air = (radius * sin(angle) + (50 - height) / tan(angle) if height < 50
           else sqrt(2 * radius * 50 - 50**2))
    return run + air, liftoff / FPS_PER_KNOT


def landing_distance(aircraft, clmax, mu):
    stall = sqrt(2 * aircraft.max_weight / (aircraft.area * density(0) * clmax))
    angle = radians(3)
    radius = (1.23 * stall)**2 / (0.2 * G)
    approach = (50 - radius * (1 - cos(angle))) / tan(angle)
    touchdown = 1.15 * stall
    return approach + radius * sin(angle) + touchdown**2 / (2 * G * mu) + 2 * touchdown


def speed_screen(aircraft, speed_ktas, altitude):
    speed = speed_ktas * FPS_PER_KNOT
    thrust = aircraft.available_hp(altitude) * aircraft.eta_cruise * 550 / speed
    drag = aircraft.drag(aircraft.max_weight, altitude, speed)
    return drag, thrust, drag * speed / (550 * aircraft.eta_cruise)


def verify_archived(concept, ledger):
    results = CONCEPT / "results"
    archive = read_csv(results / "OpenVSP_mission_summary.csv")[0]
    point = read_csv(results / "OpenVSP_design_point.csv")[0]
    checks = [
        ("Concept 1 clean CD0", concept.cd0, float(point["CD0"]), 0.000001),
        ("Concept 1 design dispatch fuel, lb", ledger.dispatch_fuel_lb, float(archive["MissionFuel_lbf"]), 0.3),
        ("Concept 1 recharge fuel, lb", ledger.charge_fuel_lb, float(archive["ChargingFuel_lbf"]), 0.1),
        ("Concept 1 pack nameplate, kWh", ledger.nameplate_kwh, float(archive["NameplatePack_kWh"]), 0.01),
        ("Concept 1 minimum SOC, percentage points", 100 * ledger.min_soc, float(archive["MinSOC_percent"]), 0.05),
    ]
    for actual, archived in zip(ledger.phases, read_csv(results / "OpenVSP_mission_segments.csv"), strict=True):
        assert actual[0] == archived["Phase"]
        checks.append((f"{actual[0]} fuel, lb", actual[1], float(archived["Fuel_lbf"]), 0.2))
    rows = []
    for metric, calculated, reference, tolerance in checks:
        error = calculated - reference
        assert abs(error) <= tolerance, (metric, calculated, reference, tolerance)
        rows.append(dict(Metric=metric, Python_value=calculated, Archived_MATLAB_value=reference,
                         Difference=error, Tolerance=tolerance))
    return rows


def main(output):
    cfg, concept, caravan, ref = load_inputs()
    rfp = design_mission(cfg)
    matched = replace(rfp, cruise_nmi=300, cruise_ktas=150, payload_lb=800)
    cruise_alt = rfp.cruise_ft
    c1_rfp = concept1_mission(concept, concept.max_weight, rfp, cfg)
    c1_short, c1_ledger = dispatch_case(concept, matched, concept1_mission, cfg, "Matched regional leg")
    c208_short, c208_ledger = dispatch_case(caravan, matched, caravan_mission, cfg, "Matched regional leg")
    c208_rfp, _ = dispatch_case(caravan, replace(rfp, cruise_ktas=matched.cruise_ktas),
                               caravan_mission, cfg, "RFP distance and payload at 150 KTAS")
    concept_rfp = mission_row("RFP design point", concept, rfp, concept.max_weight, c1_rfp,
                              "Fixed design weight")
    missions = [concept_rfp, c1_short, c208_short, c208_rfp]

    verification = verify_archived(concept, c1_rfp)
    aero = cfg["aerodynamics"]
    roc_sl, _, _ = climb_condition(concept, concept.max_weight, 0,
                                   cl_limit=aero["CLmax_clean"] - aero["CL_stall_margin"])
    roc_10k, _, _ = climb_condition(concept, concept.max_weight, cruise_alt,
                                    cl_limit=aero["CLmax_clean"] - aero["CL_stall_margin"])
    oei, _, _ = climb_condition(
        concept, concept.max_weight, 0, aero["delta_CD0_flaps_takeoff"] + aero["delta_CD0_propeller_stopped"],
        aero["delta_e_flaps_takeoff"], aero["CLmax_takeoff"] - aero["CL_stall_margin"],
        (cfg["propulsion"]["n_engines"] - 1) / cfg["propulsion"]["n_engines"],
    )
    takeoff, liftoff = water_takeoff(concept, cfg)
    landing = landing_distance(concept, aero["CLmax_landing"], 0.15)
    land_landing = landing_distance(concept, aero["CLmax_landing"], 0.35)
    _, _, cruise_hp = speed_screen(concept, rfp.cruise_ktas, cruise_alt)
    c208_roc = climb_condition(caravan, caravan.max_weight, 0)[0] * 60
    c208_speed = bisect(150, 220, lambda speed: speed_screen(caravan, speed, cruise_alt)[0] <
                        speed_screen(caravan, speed, cruise_alt)[1])

    constraints = [
        ("Wingspan", "ft", 65, concept.span, ref["wing_span_ft"], "OpenVSP projected span / Textron"),
        ("Design takeoff weight", "lb", 12500, concept.max_weight, ref["MTOW_lbf"], "Design point / Textron MTOW"),
        ("Fuel-inclusive weight buildup", "lb", concept.max_weight,
         concept.empty_and_installed_lb + c1_rfp.battery_lb + rfp.payload_lb + c1_rfp.dispatch_fuel_lb,
         None, "Includes installed battery, full payload and reserve"),
        ("Cruise shaft power at 180 KTAS and 10000 ft ISA", "shp", concept.available_hp(cruise_alt),
         cruise_hp, None, "Before recharge; add 42.35 shp for 30 kW DC"),
        ("Published maximum cruise speed", "KTAS", 180, None, ref["max_cruise_KTAS"], "Textron"),
        ("Best climb at sea level", "ft/min", 2000, roc_sl * 60, ref["max_climb_fpm"], "Screen / published maximum"),
        ("Best climb at 10000 ft ISA", "ft/min", 500, roc_10k * 60, None, "Concept 1 flat-lapse assumption"),
        ("OEI climb at sea level", "ft/min", 450, oei * 60, None, "Half turbine rating and stopped-prop drag"),
        ("Water takeoff over 50 ft", "ft", 2000, takeoff, ref["water_takeoff_distance_ft"],
         "Concept 1 screen / Textron distance; obstacle basis corroborated by Wipaire"),
        ("Water landing to stop", "ft", 2000, landing, ref["water_landing_distance_ft"],
         "Concept 1 from 50 ft; comparator obstacle basis unconfirmed"),
        ("Land landing over 50 ft", "ft", 2000, land_landing, None, "Concept 1 braking proxy"),
        ("Concept 1 water liftoff speed", "KTAS", None, liftoff, None, "1.10 times modeled stall speed"),
        ("Caravan model power-balance speed at 10000 ft", "KTAS", None, None, c208_speed,
         "Compare with published 164 KTAS; brochure test altitude unspecified"),
        ("Caravan model best climb at sea level", "ft/min", None, None, c208_roc,
         "Compare with published 1212 ft/min; independent calibration required"),
    ]
    sensitivity = []
    for label, ac, mission in [
        ("Baseline", concept, rfp),
        ("Clean CD0 -10%", replace(concept, cd0=concept.cd0 * 0.9), rfp),
        ("Clean CD0 +10%", replace(concept, cd0=concept.cd0 * 1.1), rfp),
        ("Turbine BSFC -10%", replace(concept, bsfc=concept.bsfc * 0.9), rfp),
        ("Turbine BSFC +10%", replace(concept, bsfc=concept.bsfc * 1.1), rfp),
        ("Clean CD0 and BSFC +10%", replace(concept, cd0=concept.cd0 * 1.1, bsfc=concept.bsfc * 1.1), rfp),
        ("Cruise at 165 KTAS", concept, replace(rfp, cruise_ktas=165)),
        ("Cruise at 150 KTAS", concept, replace(rfp, cruise_ktas=150)),
    ]:
        ledger = concept1_mission(ac, concept.max_weight, mission, cfg)
        sensitivity.append(dict(Variable=label, Cruise_KTAS=mission.cruise_ktas,
                                Cruise_hours=mission.cruise_hours, Dispatch_fuel_lb=ledger.dispatch_fuel_lb,
                                Delta_fuel_lb=ledger.dispatch_fuel_lb - c1_rfp.dispatch_fuel_lb,
                                Weight_buildup_margin_lb=concept.max_weight - concept.empty_and_installed_lb
                                - ledger.battery_lb - mission.payload_lb - ledger.dispatch_fuel_lb))

    ground_sensitivity = []
    for factor in (0, 0.25, 0.5, 0.75, 1):
        case, _ = dispatch_case(caravan, matched, partial(caravan_mission, ground_proxy_factor=factor),
                                cfg, "Caravan ground proxy sensitivity")
        fuel = case["Dispatch_fuel_lb"]
        ground_sensitivity.append(dict(Caravan_ground_proxy_pct=100 * factor, Caravan_dispatch_fuel_lb=fuel,
                                       Concept_1_dispatch_fuel_lb=c1_ledger.dispatch_fuel_lb,
                                       Caravan_minus_Concept_1_lb=fuel - c1_ledger.dispatch_fuel_lb))

    phases = []
    for case, ac, ledger in [(concept_rfp["Case"], concept, c1_rfp), (c1_short["Case"], concept, c1_ledger),
                              (c208_short["Case"], caravan, c208_ledger)]:
        battery_kwh = ledger.nameplate_kwh * cfg["analysis_design"]["capacity_retention"]
        cumulative_kwh = 0
        for index, (phase, fuel, draw, charge) in enumerate(ledger.phases):
            cumulative_kwh += draw - charge
            phases.append(dict(Case=case, Aircraft=ac.name, Phase=phase,
                               After_first_approach=int(index >= ledger.reserve_start),
                               Fuel_lb=fuel, Battery_draw_kwh=draw, Stored_charge_kwh=charge,
                               Battery_end_SOC_pct=100 * (ledger.departure_soc - cumulative_kwh / battery_kwh)
                               if battery_kwh else None))
    polars = []
    for ac in (concept, caravan):
        for speed in range(115, 211):
            drag, thrust, hp = speed_screen(ac, speed, cruise_alt)
            polars.append(dict(Aircraft=ac.name, KTAS=speed, Thrust_required_lbf=drag,
                               Thrust_available_lbf=thrust, Shaft_required_shp=hp,
                               Fuel_flow_lb_hr=hp * ac.bsfc))
    balk_rows = []
    _, capacity, _, takeoff_bus_kw = pack(cfg)
    approach = electric_path(concept, concept.max_weight, cfg)
    takeoff_draw = c1_rfp.phases[0][2]
    for delay in (0, 10, float("inf")):
        balk = electric_path(concept, concept.max_weight, cfg, is_balk=True, delay=delay)
        rating = cfg["analysis_design"]["electric_rating_hp"]
        peak_kw = takeoff_bus_kw * balk.electric_hp / rating
        end_soc = c1_rfp.departure_soc - (takeoff_draw + approach.draw_kwh + balk.draw_kwh) / capacity
        balk_rows.append(dict(Assist_delay_s=delay, Electric_demand_shp=balk.electric_hp,
                              Turbine_demand_shp=balk.turbine_hp, Electric_draw_kWh=balk.draw_kwh,
                              Electric_command_cap_shp=0.95 * rating, Installed_motor_rating_shp=rating,
                              Peak_battery_demand_kw=peak_kw, Battery_discharge_limit_kw=takeoff_bus_kw,
                              Post_balk_SOC_if_power_delivered_pct=100 * end_soc))

    output.mkdir(parents=True, exist_ok=True)
    write_csv(output / "mission_comparison.csv", missions)
    write_csv(output / "mission_segments.csv", phases)
    write_csv(output / "performance_checks.csv", [
        dict(Metric=m, Unit=u, Concept_1_limit=lim, Concept_1_prediction=c1, Cessna_208B_EX=c208, Basis=b)
        for m, u, lim, c1, c208, b in constraints])
    write_csv(output / "fuel_sensitivity.csv", sensitivity)
    write_csv(output / "caravan_ground_fuel_sensitivity.csv", ground_sensitivity)
    write_csv(output / "cruise_curves.csv", polars)
    write_csv(output / "early_return_assist.csv", balk_rows)
    write_csv(output / "archived_model_check.csv", verification)
    limits = [dict(Parameter="Water takeoff resistance coefficient, maximum at 2000 ft",
                   Nominal=0.1, Threshold=bisect(0.1, 0.3, lambda mu: water_takeoff(concept, cfg, mu)[0] <= 2000)),
              dict(Parameter="Water landing deceleration coefficient, minimum at 2000 ft",
                   Nominal=0.15, Threshold=bisect(0.05, 0.15, lambda mu:
                                                landing_distance(concept, aero["CLmax_landing"], mu) > 2000)),
              dict(Parameter="Landing CLmax, minimum at 2000 ft water landing",
                   Nominal=aero["CLmax_landing"], Threshold=bisect(1.5, aero["CLmax_landing"],
                                                                 lambda cl: landing_distance(concept, cl, 0.15) > 2000))]
    write_csv(output / "water_performance_sensitivity.csv", limits)
    for row in missions:
        print(f'{row["Aircraft"]} / {row["Case"]}: {row["Dispatch_fuel_lb"]:.1f} lb dispatch fuel, '
              f'{row["Average_cruise_fuel_lb_hr"]:.1f} lb/hr cruise')


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=HERE / "results")
    main(parser.parse_args().output)
