# Concept 4 final preliminary CODR values

The primary case uses 0.45 lb/(shp·hr) as a constant engineering BSFC assumption. The PT6A-67D fuel flow at the modeled operating points remains unverified.

| Parameter | Reported value | Units | Verification status |
|---|---:|---|---|
| Range | 868.976 | nmi | Modeled design range at 130 KTAS. Installed usable fuel and maximum range unverified. |
| Max TOGW | 12,101.7 | lb | Preliminary estimated takeoff gross weight. Structural maximum unverified. |
| Wingspan | 52.0833 | ft | Preliminary pass against the strict 65-ft span criterion. |
| Wing Area | 279.0 | ft² | Preliminary fixed team CAD reference. |
| Max Cruise | 198.62 | KTAS | Preliminary calculated maximum steady-level cruise in clean flight at 10,000 ft. Operating envelope unverified. |
| Fuselage Volume | 764.18 | ft³ | Preliminary external station integration. Usable cabin volume unverified. |
| Wing Loading | 43.38 | psf | Preliminary at estimated takeoff gross weight. |

**Slide-ready:** 869 nmi design mission, 12,102 lb estimated TOGW, 52.08 ft span, 279.0 ft² wing area, 198.6 KTAS modeled power limit at 10,000 ft, 764 ft³ external fuselage volume, and 43.38 psf wing loading. At the 12,500-lb team target, wing loading would be 44.80 psf. [Slide CSV](results/reference_208b/slide_values.csv)

## Primary coupled sizing

The actual 0.45 case converged in 24 iterations. OEW is 7,985.16 lb, payload is 2,430 lb, and modeled mission fuel is 1,686.42 lb. The mass closure residual is +0.086 lb and the weight margin to the team target is 398.33 lb. The installed battery is 120.162 kWh and 939.46 lb, with an 809.65-kW modeled discharge limit. The standard mission reaches 736.05 kW on the battery bus, a minimum SOC of 21.82%, and a final SOC of 26.11% after electric landing. [Summary](results/reference_208b/summary.json) · [Breakdown by component](results/reference_208b/component_weights.csv) · [Iteration history](results/reference_208b/iteration_history.csv)

One PT6A-67D drives two conceptual 300-kW generators, feeding a rectified DC bus shared with the battery. Six electric motors deliver 1,536.29 shp total nameplate and 1,305.84 shp total modeled continuous output. The turbine reference ratings are 906 kW continuous shaft and 954 kW for five minutes. Takeoff and landing in the mission are electric. At 10,000 ft the provisional lapse model gives 710.88 kW turbine shaft available and 600 kW at the generator terminals, or 588 kW on the DC bus after rectification. These hardware references do not constitute a certified integrated installation. [Power balance](results/reference_208b/power_energy_balance.csv) · [EASA PT6A type certificate](https://www.easa.europa.eu/es/downloads/7787/en) · [Safran TG600 architecture](https://www.safran-group.com/pressroom/electra-and-safran-reach-development-and-production-agreement-tg600-turbogenerator-power-el9-hybrid-2026-07-15)

## Range and cruise

The preserved RFP inputs specify 180 KTAS at MTOW and 10,000 ft density altitude as a cruise capability. The range requirement is 1,000 statute miles with full payload and 45 minutes of IFR reserve. The model allocates all 868.976 nmi to cruise, with no climb-distance credit.

| Case | Distance, nmi | Block time, h | Fuel used, lb | Final SOC | Finding |
|---|---:|---:|---:|---:|---|
| Standard mission, 130 KTAS | 868.976 | 8.28 | 1,686.42 | 26.11% | Preliminary mission closure within the weight-derived fuel allowance |
| Fixed-hardware range solve, 130 KTAS | 869.029 | 8.28 | 1,686.50 | 26.11% | Conditional fuel-weight limit |
| Best tested range speed, 144 KTAS | 886.850 | 7.76 | 1,686.47 | 26.11% | Conditional fuel-weight limit under the provisional polar and efficiency |
| Full design mission at 180 KTAS | 868.976 | 6.43 | 1,776.31 | 26.88% | Fails the 1,686.51-lb fuel allowance by 89.80 lb |

All four calculations retain the 45-minute IFR loiter and electric balked landing and landing sequence. The 180-KTAS row is a fuel-demand diagnostic, including the modeled SOC trajectory, for a mission beyond the available fuel allowance. The 130-KTAS design mission consumes about 153.2 lb in the IFR loiter and lands 11.11 percentage points above the SOC floor. Usable installed fuel capacity is unspecified. Conditional range uses estimated gross weight minus OEW and payload, and the slide reports the design mission distance. [Performance and range results](results/reference_208b/codr_performance.json) · [180-KTAS segment data](results/reference_208b/mission_180_segments.csv)

At 180 KTAS and 10,000 ft, clean level flight needs 602.97 motor shp, 493.13 kW DC, 503.19 kW at the generator terminals, and 541.07 kW turbine shaft. Margins are 94.87 kW DC, 96.81 kW at the terminals, and 169.82 kW turbine shaft. The diagnostic full mission had zero positive battery discharge during cruise. The clean level-flight power intersection is 198.62 KTAS at the estimated takeoff weight and 10,000 ft, where 588 kW DC supports about 719 shp at the motors after inverter and motor losses. VMO, usable propeller performance, thermal limits, and the installed cruise envelope remain unverified. [Capability](results/reference_208b/capability.csv) · [Power-limited curve inputs](results/reference_208b/constraint_weight_sweep.csv) · [Matching diagram](results/reference_208b/concept4_matching_208b.png)

## Geometry and comparator basis

- The team OpenVSP model `OpenVSP Models/Cessna208(Orig) - Final(Original).vsp3` supplies the wing, common fuselage origin, 41.5-ft body, and exterior fuselage stations. The selected area remains 279.0 ft². The Cessna 208B POH reports 279.4 ft². Wing loading is 12,101.6706 / 279.0 = 43.3752 lb/ft². [208B POH](https://data.tmorris.net/aviation/poh/rsv/doc/cessna-poh/Cessna_208_C208B-G1000_Grandcaravan_POH-PIM_2008.pdf#page=16)
- External fuselage volume is the longitudinal integral of shape-preserving cubic sectional areas. At each CAD station the enclosed superellipse area is width × height × Γ(1+1/n)² / Γ(1+2/n). The ellipse station uses n = 2 and the end points have zero area. Interior trim, equipment, floors, and seating are outside this calculation. [Geometry inputs](Concept4_reference_aircraft.json) · [Station areas](results/reference_208b/fuselage_sections.csv)
- The DHC-3 three-view supports the 21-ft-2-in horizontal-tail span. The 84.0-ft² horizontal area, 60.2-ft² vertical area and 50%-fin-height mount are Concept 4 design targets. Station arms use the team Concept 4 CAD. [DHC-3 three-view](https://data.ntsb.gov/Docket/Document/docBLOB?FileExtension=pdf&FileName=CEN19MA141AB+Airworthiness+Appendix+A+-+Figures-Rel.pdf&ID=9063077#page=2)
- The baseline 8750 pair supplies 16,480 lb of published full freshwater displacement. At primary TOGW the 80% reserve criterion requires 21,783 lb, a 5,303-lb deficit. At the team target the deficit is 6,020 lb. The Wipline 13000 comparator has positive full-displacement margin on paper. Attachment loads, gear and hull clearances, and eligible volume require further integration. [Float comparison](results/reference_208b/float_buoyancy_comparison.csv) · [Wipaire 13000](https://www.wipaire.com/wipline-floats/wipline-13000-floats/)

## Requirement dispositions

| Check | Status | Evidence or remaining verification |
|---|---|---|
| Weight convergence and payload | PASS | Numerical closure with 2,430 lb payload. |
| 12,500-lb team target | PASS | Estimated TOGW is 398.33 lb below the team target. |
| 180 KTAS at 10,000 ft at estimated TOGW | PRELIMINARY PASS | Continuous generator-only power balance has 94.87 kW DC margin. |
| 2,000 fpm at sea level | PRELIMINARY PASS | 1,292.9 shp and 469.4 kW battery required within instantaneous limits. Climb duration and thermal performance unverified. |
| 500 fpm at 10,000 ft | PRELIMINARY PASS | 669.4 shp and 219.0 kW battery required within instantaneous limits. |
| Generator and battery limits in nominal mission | PRELIMINARY PASS | Modeled terminal and bus limits, SOC and discharge limits respected. Installed peak duty and thermal performance unverified. |
| Wing span | PRELIMINARY PASS | 52.0833 ft is strictly below 65 ft. |
| Landing-stall screen | FAIL | 43.38 psf exceeds the provisional 75-KIAS screen of about 41.9 psf. Water landing distance remains unverified. |
| 80% float reserve buoyancy | FAIL | 8750 full displacement is 5,303 lb short before eligible-volume restrictions. |
| Range and IFR reserve | UNVERIFIED | 130-KTAS design mission closes under the mass-only fuel allowance. Installed usable fuel is unknown. |
| Diagnostic full-range mission at 180 KTAS | FAIL | 89.80 lb short under the fixed weight fuel budget. The RFP speed requirement is a separate capability check. |
| Turbine loss at required sea-level climb | FAIL | 1,057.4 kW battery bus demand exceeds the 809.65-kW pack limit. |
| Single generator-machine loss | UNVERIFIED | 294 kW DC remains. Pack can meet the modeled instantaneous shortfall at both screened conditions. Endurance and fault isolation remain open. |
| Motor-out, water distances, structural strength, stability and flooding | UNVERIFIED | Require additional data and analyses. |

## Constant BSFC sensitivity

| BSFC, lb/(shp·hr) | TOGW, lb | OEW, lb | Fuel, lb | Battery, kWh / lb | Motors, shp | Final SOC | Team target margin, lb |
|---|---:|---:|---:|---:|---:|---:|---:|
| 0.40 historical assumption | 11,841.3 | 7,935.9 | 1,475.2 | 118.29 / 939.46 | 1,498.8 | 25.59% | +658.7 |
| 0.55 preliminary sensitivity | 12,650.4 | 8,089.2 | 2,131.3 | 124.14 / 939.46 | 1,615.7 | 27.17% | −150.4 |
| 0.65 conservative sensitivity | 13,252.9 | 8,210.3 | 2,612.7 | 128.55 / 944.71 | 1,703.6 | 28.24% | −752.9 |

The sensitivity rows are independently sized. All retain the exact 8750 buoyancy failure. [Sensitivity CSV](results/reference_208b/fuel_sensitivity.csv)

Run `study = run_concept4_reference_study();` in MATLAB from this folder. The study starts from [active inputs](Concept4_reference_aircraft.json) and [integration assumptions](Concept4_integration_assumptions.json). It uses [coupled sizing](run_concept4_lightweight_fixedwing.m), [mission integration](Concept4Mission.m), and [CODR analyses](c4_codr_performance.m). The 0.45 files are in the output root. The three sensitivity cases are reported together in the sensitivity CSV and plot.
