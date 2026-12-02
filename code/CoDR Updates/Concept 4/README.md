# Concept 4 208B-derived series-hybrid reference

The active reference fixes the wing at 279.0 ft² and 52.083333 ft span. It uses the team 208B-derived fuselage, Wipline 8750-inspired amphibious floats, a DHC-3-inspired cruciform tail, six distributed electric motors, and one PT6A-67D driving two conceptual 300-kW generator machines. The Tidal Flight requirements and 2,430-lb payload carry forward.

The MATLAB runners resolve inputs and outputs within this project folder. The shared OpenVSP drawings are provenance references for the stored geometry inputs. The MATLAB analyses and tests use the local inputs and fixtures.

## Run in MATLAB from this folder

The seven preliminary CODR values are **869 nmi modeled design range**, **12,102 lb estimated TOGW**, **52.08 ft wingspan**, **279.0 ft² wing area**, **198.6 KTAS preliminary calculated maximum steady-level cruise at 10,000 ft**, **764 ft³ external fuselage volume**, and **43.38 psf wing loading**. The baseline fails the reserve-buoyancy and provisional landing-stall screens. Installed usable fuel remains unverified, and the full-range mission at 180 KTAS exceeds the modeled fuel allowance by 89.80 lb.

```matlab
study = run_concept4_reference_study();
r = study.primary;
d = study.diagram;
disp(r.capability)
disp(r.verification.checks)
```

The primary CODR case uses **0.45 lb/(shp hr)**. The 0.40, 0.55 and 0.65 sensitivities are reported together in [fuel_sensitivity.csv](results/reference_208b/fuel_sensitivity.csv) and its companion plot. See [final CODR values](CONCEPT4_FINAL_VALUES.md) and the [slide CSV](results/reference_208b/slide_values.csv).

The project uses `Concept4_reference_aircraft.json` and `Concept4_integration_assumptions.json`. Outputs go to `results/reference_208b` by default. The full study writes sizing, capability, mission, range, sensitivity, and matching-diagram outputs. Pass a directory to `run_concept4_reference_study(output_dir)` to generate a separate set.

The standard route is water-to-water. Ground operations, takeoff, balked landing, and landing are electric. The mission cruises at 130 KTAS, and the separate capability check uses 180 KTAS. To model other routes, use `Concept4Mission.plan` and `Concept4Mission.run` with `departure_surface`, `arrival_surface`, and the applicable `surface_inputs` entries `land_taxi`, `runway_takeoff`, and `runway_landing`. Each entry needs `shaft_hp` and `duration_min`.

## Matching diagram

Run the corrected matching diagram on its own with:

```matlab
diagram = run_concept4_matching_diagram_208b();
diagram.figure.Visible = 'on';
```

The [matching diagram](results/reference_208b/concept4_matching_208b.png) and its editable FIG use the fixed-wing sweep in [constraint_weight_sweep.csv](results/reference_208b/constraint_weight_sweep.csv). The plotted curves and screen flags are saved in [concept4_matching_208b.csv](results/reference_208b/concept4_matching_208b.csv). The shaded region is a preliminary power-only screen. Stall and buoyancy are separate checks.

## Interpret the screens

- Geometry and generating hardware stay fixed during weight closure. Motor nameplate and battery are sized. The battery mass uses the larger of installed-energy and discharge-power estimates. The mission then runs with that installed pack and its SOC and power limits.
- Concept 4 places its 600-kW electrical cap at the generator terminals, upstream of the 98% rectifier. The resulting DC bus cap is 588 kW when the turbine can support the terminal cap. Tables report turbine shaft, generator terminals, DC bus, battery bus, and motor shaft power separately. The modeled takeoff is electric, so the turbine’s five-minute rating is recorded for reference and continuous shaft power governs generating availability.
- Exact reference floats provide 16,480 lb of published full freshwater displacement. The requirement at the 12,500-lb team target is 22,500 lb, leaving a 6,020-lb shortfall before the below-cabin-floor restriction. The result also reports the shortfall at the computed weight.
- The water takeoff allowance remains 900 shaft hp for two minutes. Water distance and obstacle clearance, below-floor and flooded compartment eligibility, heel, yaw and endurance after failure, thermal limits, and recharge for repeated legs remain unverified. The stall boundary assumes 75 KIAS, standard sea-level density, the configured landing CLmax, and a landing-to-takeoff weight ratio of 1.0. See [assumptions and sources](THW5_ASSUMPTIONS.md).

## Tests

```matlab
t = runtests({'Concept4MissionRouteTest.m','SeaplanePropBatteryTest.m','Concept4ReferenceTest.m'});
assert(all([t.Passed]))
test_concept4_integration
```

Route and battery tests load the current reference configuration and the published primary sizing summary. The integration test exercises the current fixed-wing models directly. For a quick check without writing results, run `run_concept4_smoke()`.
