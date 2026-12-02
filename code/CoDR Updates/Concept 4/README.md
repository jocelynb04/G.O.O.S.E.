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

The study uses **0.45 lb/(shp hr)** as the primary CODR engineering assumption. The 0.40, 0.55 and 0.65 runs are sensitivities under `bsfc_040`, `bsfc_055` and `bsfc_065`. The primary directory includes sizing, power and requirement tables, the 180-KTAS mission, model-limited cruise and range calculations, and the external fuselage section integration. See [final CODR values](CONCEPT4_FINAL_VALUES.md) and [slide CSV](results/reference_208b/slide_values.csv).

The runner uses `Concept4_reference_aircraft.json` and `Concept4_integration_assumptions.json`. Sizing and plotting write to `results/reference_208b` by default. Sizing exports the summary, iteration history, capability points, and mission segments. The diagram exports the fixed-wing weight sweep and PNG/FIG. `run_concept4_constraints_12500(r)` returns the sweep and a 12,500-lb team-weight slice without making figures. A custom directory can be passed as the second argument, and an empty second argument suppresses writes. A numeric first argument to the sizing runner must equal 279.0 ft².

The standard route is water-to-water. Ground operations, takeoff, balked landing, and landing are electric. The mission cruises at 130 KTAS, and the separate capability check uses 180 KTAS. To model other routes, use `Concept4Mission.plan` and `Concept4Mission.run` with `departure_surface`, `arrival_surface`, and the applicable `surface_inputs` entries `land_taxi`, `runway_takeoff`, and `runway_landing`. Each entry needs `shaft_hp` and `duration_min`.

## Interpret the screens

- Geometry and generating hardware stay fixed during weight closure. Motor nameplate and battery are sized. The battery mass uses the larger of installed-energy and discharge-power estimates. The mission then runs with that installed pack and its SOC and power limits.
- Concept 4 places its 600-kW electrical cap at the generator terminals, upstream of the 98% rectifier. The resulting DC bus cap is 588 kW when the turbine can support the terminal cap. Tables report turbine shaft, generator terminals, DC bus, battery bus, and motor shaft power separately. The modeled takeoff is electric, so the turbine’s five-minute rating is recorded for reference and continuous shaft power governs generating availability.
- Exact reference floats provide 16,480 lb of published full freshwater displacement. The requirement at the 12,500-lb team target is 22,500 lb, leaving a 6,020-lb shortfall before the below-cabin-floor restriction. The result also reports the shortfall at the computed weight.
- The water takeoff allowance remains 900 shaft hp for two minutes. Water distance and obstacle clearance, below-floor and flooded compartment eligibility, heel, yaw and endurance after failure, thermal limits, and recharge for repeated legs remain unverified. The stall boundary assumes 75 KIAS, standard sea-level density, the configured landing CLmax, and a landing-to-takeoff weight ratio of 1.0. See [assumptions and sources](THW5_ASSUMPTIONS.md).

## Test and reproduce the historical cases

```matlab
t = runtests({'Concept4MissionRouteTest.m','SeaplanePropBatteryTest.m','Concept4ReferenceTest.m'});
assert(all([t.Passed]))
test_concept4_integration
```

The original inputs are captured in `regression_fixtures/historical_requirements.json` and `historical_integration_assumptions.json`. The historical unit and integration tests use these snapshots. Historical 300/325/350-ft² summaries, histories, and figures remain in their original locations. The old variable-area solver is available for historical reproduction through `run_concept4_sizing()`. It writes to `results/legacy_reproduction`. Pass that directory to `plot_concept4_results` for legacy plots. The legacy requirements JSON is included for historical context. For the historical fixed-area trade, call `run_concept4_historical_fixedwing(300)`, `run_concept4_historical_fixedwing(325)`, and `run_concept4_historical_fixedwing(350)`. See [historical figure provenance](results/thw5_final/FIGURE_PROVENANCE.md).
