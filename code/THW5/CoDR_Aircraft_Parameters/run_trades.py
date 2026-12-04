"""Compare THW5 wing loading, battery sizing and takeoff gross weight."""

import argparse
import csv
import json
from dataclasses import dataclass
from math import cos, isclose, radians, sin, sqrt, tan
from pathlib import Path


HERE = Path(__file__).resolve().parent
TEAM_WEIGHT = 12_500.0
SPAN_LIMIT = 65.0
LANDING_DISTANCE = 2_000.0
OBSTACLE_HEIGHT = 50.0
LANDING_COEFFICIENTS = (0.15, 0.30)
RHO = 101325 / (287.05287 * 288.15) * 0.3048**3 / 14.5939029
G = 32.174
LB_PER_KG = 2.20462262
KW_PER_HP = 0.74569987
PACK_CAPABILITY_FACTORS = (0.9, 0.95, 1.0, 1.05, 1.1)


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def read_csv(path):
    with path.open(encoding="utf-8-sig", newline="") as handle:
        return list(csv.DictReader(handle))


def write_csv(path, rows):
    with path.open("w", encoding="utf-8", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)


@dataclass(frozen=True)
class Geometry:
    name: str
    area: float
    span: float
    landing_cl: float

    @property
    def aspect_ratio(self):
        return self.span**2 / self.area


@dataclass(frozen=True)
class Battery:
    name: str
    capacity: float
    mass: float
    report_mass: float | None
    mass_evidence: str
    energy_density_wh_kg: float
    duty_basis: str
    source: str
    energy_based_mass_lb: float | None = None
    power_based_mass_lb: float | None = None
    require_bus_kw: float | None = None
    battery_bus_limit_kw: float | None = None
    varied_specific_power_kw_kg: float | None = None


@dataclass(frozen=True)
class WeightCase:
    name: str
    report_weight: float
    trial_weight: float
    empty_with_battery: float | None
    payload: float | None
    fuel: float | None
    total: float | None
    status: str


def load_inputs(thw5):
    source = read_json(HERE / "thw5_report_inputs.json")
    r1, r2, r3, r4 = source["concepts"]
    c1 = thw5 / "Concept_1" / "Jason_Edits"
    c2 = thw5 / "Concept_2"
    c3 = thw5 / "Concept_3" / "Concept3_Debug_Copy"
    c4 = thw5 / "Concept_4"
    c1_config = c1 / "Concept1_requirements.json"
    if not c1_config.exists():
        c1_config = c1 / "Concept1_requirements_template.json"
    j1 = read_json(c1_config)
    j2 = read_json(c2 / "Inputs" / "Ttpa_requirements_Concept2.json")
    j3 = read_json(c3 / "concept3.json")
    j4 = read_json(c4 / "concept4_aero_hydro_requirements.json")
    p1 = read_csv(c1 / "results" / "OpenVSP_design_point.csv")[0]
    m1 = read_csv(c1 / "results" / "OpenVSP_mission_summary.csv")[0]
    phases1 = read_csv(c1 / "results" / "OpenVSP_mission_segments.csv")
    p2 = read_json(c2 / "Results" / "Current" / "concept2_study.json")
    m2 = next(r for r in read_csv(c2 / "Results" / "Current" / "comparison_metrics.csv")
              if r["case_name"] == "go_around_reserve")
    candidates4 = [read_json(c4 / "results" / f"fixedwing_{area}" / "summary.json") for area in (300, 325, 350)]
    p4 = candidates4[1]

    for report, archived in zip(source["concepts"],
                                (float(p1["WingArea_ft2"]), p2["assessment"]["S_ref"],
                                 j3["geometry"]["openvsp_reference"]["wing_area_ft2"], p4["wing_area_ft2"]),
                                strict=True):
        assert isclose(report["report_wing_area_ft2"], archived, abs_tol=0.005)
    assert round(p2["estimated_takeoff_mass_lb"]) == r2["report_togw_lb"]
    geometries = [
        Geometry(r1["concept"], r1["report_wing_area_ft2"], r1["report_span_ft"], r1["water_landing_CLmax"]),
        Geometry(r2["concept"], r2["report_wing_area_ft2"], r2["report_span_ft"], j2["aerodynamics"]["CLmax_landing"]),
        Geometry(r3["concept"], r3["report_wing_area_ft2"], r3["report_span_ft"], j3["aerodynamics"]["CLmax_landing"]),
        Geometry(r4["concept"], r4["report_wing_area_ft2"], p4["wing_span_ft"], j4["aerodynamics"]["CLmax_landing"]),
    ]

    s1 = j1["analysis_design"]
    bus1 = max(float(row["BatteryPeak_kW"]) for row in phases1)
    capacity1 = float(m1["NameplatePack_kWh"])
    mass1 = float(m1["Battery_lbf"])
    assert isclose(bus1 / (s1["capacity_retention"] * s1["discharge_C"]), capacity1, abs_tol=0.001)
    assert isclose(capacity1 * 1000 / s1["pack_Wh_kg"] * LB_PER_KG, mass1, abs_tol=0.02)
    pack2 = p2["pack_concept"]
    mass2 = p2["assessment"]["OEW_breakdown"]["battery"]
    assert isclose(pack2["pack_mass_kg"] * LB_PER_KG, mass2, abs_tol=0.02)
    prop3 = j3["propulsion"]
    cap3 = prop3["battery_capacity_kwh"]
    energy_mass3 = cap3 / prop3["battery_specific_energy_kwh_per_kg"] * LB_PER_KG
    # Replicate the debug pack mass formula at its aggregate motor rating.
    motor_bus3 = prop3["P_SL_hp"] * KW_PER_HP / (prop3["inverter_efficiency"] * prop3["motor_efficiency"])
    power_mass3 = motor_bus3 / (prop3["battery_discharge_efficiency"]
                                * prop3["battery_specific_power_kw_per_kg"]) * LB_PER_KG
    prop4 = j4["propulsion"]
    cap4 = p4["battery_capacity_kwh"]
    bus4 = p4["peak_mission_battery_bus_kw"]
    energy_mass4 = cap4 / prop4["battery_specific_energy_kwh_per_kg"] * LB_PER_KG
    power_mass4 = 1.10 * bus4 / (prop4["battery_discharge_efficiency"]
                                 * prop4["battery_specific_power_kw_per_kg"]) * LB_PER_KG
    assert isclose(max(energy_mass4, power_mass4), p4["battery_mass_lb"], abs_tol=0.02)

    batteries = [
        Battery(r1["concept"], capacity1, mass1, r1["report_pack_mass_lb"], "Later installed-model case",
                s1["pack_Wh_kg"], "Peak discharge at 8C and 80% retained capacity",
                "Concept_1/Jason_Edits/results/OpenVSP_mission_summary.csv", power_based_mass_lb=mass1,
                require_bus_kw=bus1, battery_bus_limit_kw=bus1),
        Battery(r2["concept"], pack2["nominal_energy_kWh"], mass2, r2["report_pack_mass_lb"],
                "Pack mass in the saved 415 ft² trial weight buildup",
                p2["assumptions"]["battery_specific_energy_Wh_kg"],
                "Mission and source-power checks with rounded cell groups",
                "Concept_2/Results/Current/concept2_study.json"),
        Battery(r3["concept"], cap3, max(energy_mass3, power_mass3), None, "Debug model only",
                1000 * prop3["battery_specific_energy_kwh_per_kg"], "Energy exceeds the debug model's power-based mass",
                "Concept_3/Concept3_Debug_Copy/concept3.json and TtpaProp.m",
                energy_based_mass_lb=energy_mass3, power_based_mass_lb=power_mass3,
                battery_bus_limit_kw=prop3["battery_discharge_power_limit_kw"]),
        Battery(r4["concept"], cap4, p4["battery_mass_lb"], r4["report_pack_mass_lb"], "Coupled 325 ft² candidate",
                1000 * prop4["battery_specific_energy_kwh_per_kg"], "Peak power governs installed battery mass",
                "Concept_4/results/fixedwing_325/summary.json", energy_based_mass_lb=energy_mass4,
                power_based_mass_lb=power_mass4, require_bus_kw=bus4,
                battery_bus_limit_kw=p4["battery_bus_power_capability_kw"],
                varied_specific_power_kw_kg=prop4["battery_specific_power_kw_per_kg"]),
    ]

    requirements = j1["aircraft_requirements"]
    payload1 = ((requirements["passengers"] + requirements["pilots"]) * requirements["occupant_weight_lb"]
                + requirements["passengers"] * requirements["passenger_baggage_lb_each"])
    gross1 = float(m1["InstalledMissionWeight_lbf"])
    fuel1 = float(m1["MissionFuel_lbf"])
    weights = [
        WeightCase(r1["concept"], r1["report_togw_lb"], float(p1["DesignWeight_lbf"]),
                   gross1 - payload1 - fuel1, payload1, fuel1, gross1, "Later installed mission buildup"),
        WeightCase(r2["concept"], r2["report_togw_lb"], float(m2["evaluated_weight_lb"]),
                   float(m2["aircraft_empty_excluding_crew_lb"]), float(m2["crew_lb"]) + float(m2["passengers_and_baggage_lb"]),
                   float(m2["loaded_fuel_for_case_lb"]), p2["estimated_takeoff_mass_lb"], "Unclosed trial budget"),
        WeightCase(r3["concept"], r3["report_togw_lb"], r3["report_togw_lb"], None, None, None, None,
                   "Report evaluation without passengers; full-payload closure open"),
        WeightCase(r4["concept"], r4["report_togw_lb"], r4["report_togw_lb"], p4["estimated_OEW_lb"],
                   p4["payload_lb"], p4["mission_fuel_lb"], p4["weight_lb"], "Converged 325 ft² candidate"),
    ]
    for w, b in zip(weights, batteries, strict=True):
        if w.total is not None:
            assert isclose(w.empty_with_battery + w.payload + w.fuel, w.total, abs_tol=0.02)
            assert w.empty_with_battery > b.mass
    return source, geometries, batteries, weights, candidates4, float(p1["LandingMaximumWingLoading"]), j1


def landing_distance(loading, clmax, mu):
    stall = sqrt(2 * loading / (RHO * clmax))
    angle = radians(3)
    radius = (1.23 * stall)**2 / (0.2 * G)
    approach = (OBSTACLE_HEIGHT - radius * (1 - cos(angle))) / tan(angle)
    touchdown = 1.15 * stall
    return approach + radius * sin(angle) + 2 * touchdown + touchdown**2 / (2 * G * mu)


def landing_loading_cap(clmax, mu):
    lower, upper = 0.0, 80.0
    assert landing_distance(lower, clmax, mu) < LANDING_DISTANCE < landing_distance(upper, clmax, mu)
    for _ in range(50):
        middle = (lower + upper) / 2
        if landing_distance(middle, clmax, mu) < LANDING_DISTANCE:
            lower = middle
        else:
            upper = middle
    return (lower + upper) / 2


def wing_tables(geometries):
    baseline, sweep, landing = [], [], []
    for c in geometries:
        wing_loading = TEAM_WEIGHT / c.area
        caps = [landing_loading_cap(c.landing_cl, mu) for mu in LANDING_COEFFICIENTS]
        baseline.append(dict(Concept=c.name, Source_reference_wing_area_ft2=c.area, Source_projected_span_ft=c.span,
                             Aspect_ratio=c.aspect_ratio, Loading_at_12500_lb_ft2=wing_loading, Landing_CLmax=c.landing_cl,
                             Wing_area_min_for_common_landing_screen_ft2=TEAM_WEIGHT/caps[0],
                             Wing_area_min_at_landing_mu_0p30_ft2=TEAM_WEIGHT/caps[1],
                             Wing_area_at_65_ft_span_ft2=SPAN_LIMIT**2/c.aspect_ratio))
        for percent in range(-20, 31, 5):
            factor = 1 + percent/100
            area = c.area*factor
            span = c.span*sqrt(factor)
            sweep.append(dict(Concept=c.name, Gross_weight_lb=TEAM_WEIGHT, Wing_area_change_pct=percent, Wing_area_ft2=area,
                              Wing_loading_lb_ft2=TEAM_WEIGHT/area, Projected_span_ft=span,
                              Span_screen_pass=span < SPAN_LIMIT, Landing_screen_pass_at_mu_0p15=TEAM_WEIGHT/area <= caps[0]))
        for mu, cap in zip(LANDING_COEFFICIENTS, caps, strict=True):
            landing.append(dict(Concept=c.name, Landing_deceleration_mu=mu, Max_wing_loading_lb_ft2=cap,
                                Min_wing_area_ft2=TEAM_WEIGHT/cap,
                                Landing_distance_at_saved_area_ft=landing_distance(wing_loading,c.landing_cl,mu)))
    return baseline, sweep, landing


def sizing_tables(batteries, weights):
    battery_rows, sensitivity, buildup = [], [], []
    for b, w in zip(batteries, weights, strict=True):
        battery_rows.append(dict(Concept=b.name, Model_nameplate_kWh=b.capacity, Model_pack_mass_lb=b.mass,
                                 Report_pack_mass_lb=b.report_mass, Mass_basis=b.mass_evidence,
                                 Specific_energy_Wh_kg=b.energy_density_wh_kg, Duty_basis=b.duty_basis,
                                 Energy_based_mass_lb=b.energy_based_mass_lb, Power_based_mass_lb=b.power_based_mass_lb,
                                 Peak_battery_bus_demand_kW=b.require_bus_kw, Installed_battery_bus_limit_kW=b.battery_bus_limit_kw,
                                 Source=b.source))
        has_buildup = w.total is not None
        margin = TEAM_WEIGHT - w.total if has_buildup else None
        buildup.append(dict(Concept=w.name, Report_table10_weight_lb=w.report_weight, Source_trial_or_reference_lb=w.trial_weight,
                            Modeled_empty_excluding_pack_lb=w.empty_with_battery-b.mass if has_buildup else None,
                            Battery_mass_in_buildup_lb=b.mass if has_buildup else None, Occupants_and_baggage_lb=w.payload,
                            Loaded_fuel_lb=w.fuel, Modeled_buildup_lb=w.total,
                            Margin_to_12500_lb=margin, Buildup_status=w.status))
        vary_power = b.varied_specific_power_kw_kg is not None
        parameter = "Pack specific power" if vary_power else "Pack specific energy"
        units = "kW/kg" if vary_power else "Wh/kg"
        parameter_base = b.varied_specific_power_kw_kg if vary_power else b.energy_density_wh_kg
        energy_base = b.energy_based_mass_lb if b.energy_based_mass_lb is not None else b.mass
        for factor in PACK_CAPABILITY_FACTORS:
            # Where the source computes both mass floors, hold the other floor fixed.
            energy_mass = energy_base if vary_power else energy_base/factor
            power_mass = b.power_based_mass_lb if b.energy_based_mass_lb is not None else None
            if vary_power:
                power_mass /= factor
            pack_mass = max(energy_mass, power_mass or 0)
            if factor == 1:
                assert isclose(pack_mass, b.mass, abs_tol=0.02)
                pack_mass = b.mass
            change = pack_mass-b.mass
            gross = w.total+change if has_buildup else None
            sensitivity.append(dict(Concept=b.name, Parameter=parameter, Parameter_units=units,
                                    Baseline_parameter_value=parameter_base, Parameter_value=parameter_base*factor,
                                    Parameter_change_pct=round(100*(factor-1)),
                                    Pack_mass_lb=pack_mass, Delta_pack_mass_lb=change,
                                    Held_mass_floor_lb=(energy_mass if vary_power else power_mass),
                                    Fixed_other_weight_TOGW_lb=gross,
                                    Fixed_other_weight_margin_to_12500_lb=TEAM_WEIGHT-gross if has_buildup else None,
                                    Pack_mass_basis=b.mass_evidence))
    return battery_rows, sensitivity, buildup


def concept4_power_transition(battery, weight):
    allowable_pack_lb = TEAM_WEIGHT - (weight.total - battery.mass)
    assert allowable_pack_lb > battery.energy_based_mass_lb
    reference = battery.varied_specific_power_kw_kg
    min_power = reference * battery.power_based_mass_lb / allowable_pack_lb
    energy_crossover = reference * battery.power_based_mass_lb / battery.energy_based_mass_lb
    return dict(Concept=battery.name, Team_weight_target_lb=TEAM_WEIGHT,
                Max_pack_mass_at_target_lb=allowable_pack_lb, Baseline_specific_power_kW_kg=reference,
                Min_specific_power_at_weight_target_kW_kg=min_power,
                Specific_power_change_at_weight_target_pct=100*(min_power/reference-1),
                Energy_mass_floor_lb=battery.energy_based_mass_lb,
                Specific_power_at_energy_mass_floor_kW_kg=energy_crossover)


def run(thw5, output):
    report, geometries, batteries, weights, c4_cases, previous_c1_cap, j1 = load_inputs(thw5)
    assert isclose(landing_loading_cap(j1["aerodynamics"]["CLmax_landing"], LANDING_COEFFICIENTS[0]),
                   previous_c1_cap, abs_tol=0.002)
    baseline, area, landing = wing_tables(geometries)
    battery_inputs, battery_sensitivity, gross = sizing_tables(batteries, weights)
    crosswalk = [
        dict({key: value for key, value in row.items()
              if key.startswith("report_") or key in ("concept", "source_location")},
             analysis_area_ft2=c.area, analysis_span_ft=c.span)
        for row, c in zip(report["concepts"], geometries, strict=True)
    ]
    crosswalk.append(dict(report["comparator"], analysis_area_ft2=None, analysis_span_ft=None))
    output.mkdir(parents=True, exist_ok=True)
    datasets = {
        "concept_baselines": baseline, "wing_area_sweep": area, "landing_assumption_sweep": landing,
        "battery_sizing_inputs": battery_inputs, "battery_sensitivity": battery_sensitivity,
        "concept4_battery_threshold": [concept4_power_transition(batteries[3], weights[3])],
        "takeoff_gross_weight_buildup": gross, "thw5_report_crosswalk": crosswalk,
        "concept4_coupled_candidates": [
            dict(Wing_area_ft2=row["wing_area_ft2"], Gross_weight_lb=row["weight_lb"],
                 Wing_loading_lb_ft2=row["weight_lb"]/row["wing_area_ft2"],
                 Margin_to_team_target_lb=row["weight_margin_lb"], Mission_fuel_lb=row["mission_fuel_lb"],
                 Battery_mass_lb=row["battery_mass_lb"], Closure_residual_lb=row["mass_closure_residual_lb"])
            for row in c4_cases],
    }
    for name, rows in datasets.items():
        write_csv(output / f"{name}.csv", rows)
    for b, w in zip(batteries, weights, strict=True):
        gross_label = f"{w.total:,.0f} lb buildup" if w.total is not None else "full-payload buildup open"
        print(f"{b.name}: pack {b.capacity:.1f} kWh and {b.mass:,.0f} lb; {gross_label}.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--thw5", type=Path, default=HERE.parent)
    parser.add_argument("--output", type=Path, default=HERE / "results")
    args = parser.parse_args()
    run(args.thw5, args.output)
