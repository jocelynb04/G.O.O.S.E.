# CoDR aircraft parameter trades for Concepts 1–4

The three trades are **wing area and wing loading**, **battery sizing**, and **takeoff gross weight**. The submitted THW5 report is the source for comparison geometry and evaluation weights. The saved MATLAB results supply the component buildups and pack values where available. Results retain the original concept and mission basis.

## 1. Wing area and wing loading

The comparison applies the team's 12,500 lb target to the THW5 Table 10 wing areas. Each curve varies wing area from −20% to +30% at fixed aspect ratio. Wing loading is weight divided by wing area. The shared landing screen compares the area needed to stop within 2,000 ft from 50 ft with the area at the 65 ft span boundary.

| Concept | Report wing area | Wing loading at 12,500 lb | Minimum modeled landing area at μ = 0.15 | Minimum modeled landing area at μ = 0.30 | Area at 65 ft span |
|---|---:|---:|---:|---:|---:|
| 1 | 713.71 ft² | 17.51 lb/ft² | 723.7 ft² | 405.5 ft² | 724.8 ft² |
| 2 | 415.00 ft² | 30.12 lb/ft² | 789.5 ft² | 442.4 ft² | 528.5 ft² |
| 3 | 343.71 ft² | 36.37 lb/ft² | 755.2 ft² | 423.2 ft² | 623.8 ft² |
| 4 | 325.00 ft² | 38.46 lb/ft² | 789.5 ft² | 442.4 ft² | 528.1 ft² |

Concept 1's report uses both 0.15 and 0.30 for landing deceleration and gives **2.4** for water-specific maximum lift. At the reported wing area the shared model gives **2,013 ft** at μ = 0.15 and **1,593 ft** at μ = 0.30. Its modeled area band at μ = 0.15 is **723.7 to under 724.8 ft²**. The landing comparison depends on the assumed braking and lift.

Table 8's **52.8257 lb/ft²** Concept 3 matching-diagram point is a separate value from the loading calculated with the reported reference area. Concept 4's Tables 9 and 10 list **64 ft** span and Figure 12 labels it as a design-span bound. The coupled model uses AR 8 and **50.99 ft** actual span at 325 ft². That geometry sets the Concept 4 span boundary in this study. [Wing figure](results/01_wing_area_and_loading.png) · [Wing-area sweep](results/wing_area_sweep.csv) · [Landing coefficient sensitivity](results/landing_assumption_sweep.csv)

## 2. Battery sizing

Two physical constraints can set pack mass. The energy constraint divides required nameplate energy by pack-specific energy. The power constraint divides required peak electrical power, including the applicable sizing margin, by available specific power after losses. The larger mass controls when a model explicitly sizes to both. The concepts use different power schedules, reserve treatments, and sizing methods.

| Concept | Saved-model pack | Basis and report cross-check |
|---|---:|---|
| 1 | **74.1 kWh / 544 lb** | Later installed-model case. A 474 kW peak divided by 8C and 80% retained capacity gives 74.1 kWh. At 300 Wh/kg this is 544 lb. The earlier report case gives about **355 lb**, based on about **32 kWh per modeled electric phase**, 250 Wh/kg, and 80% usable energy. |
| 2 | **396.72 kWh / 4,373 lb** | Saved fixed-tail mission and weight buildup, including the selected cell grouping. The report also gives 396.72 kWh and quotes approximately **4,272 lb**. The saved 4,373 lb value is used in the weight stack so it reconciles with the repository's 18,856 lb budget. |
| 3 | **150 kWh / 1,323 lb** | Repository debug case only. At 250 Wh/kg the energy mass is 600 kg and exceeds the debug formula's power-based mass of about 478 kg. The THW5 report does not give a pack associated with the resized design case. |
| 4 | **121.9 kWh / 939 lb** | Coupled 325 ft² candidate. The energy floor is about 896 lb. The 736 kW modeled bus demand with a 10% power margin, 2 kW/kg specific power, and 95% discharge efficiency gives **939 lb**, which governs. The model reports approximately **810 kW** available at the bus. |

The trade uses **±10% one input at a time**, with ±5% intermediate points in the CSV. This is a local design sensitivity around each baseline. The sweep width is a study choice without an assigned confidence level. The mission demands and the other battery inputs stay fixed. A mass calculated as demand divided by a per-kilogram rating changes inversely with that rating. A 10% lower rating increases that mass by 11.1%. Concept 2 has the largest absolute changes because its baseline pack is much heavier.

| Concept | Input varied | Mass change at −10% | Mass change at +10% |
|---|---|---:|---:|
| 1 | Pack specific energy, 270–330 Wh/kg around 300 Wh/kg | +60 lb | −49 lb |
| 2 | Pack specific energy, 180–220 Wh/kg around 200 Wh/kg | +486 lb | −398 lb |
| 3 | Debug pack specific energy, 225–275 Wh/kg around 250 Wh/kg | +147 lb | −120 lb |
| 4 | Pack specific power, 1.8–2.2 kW/kg around 2.0 kW/kg | +104 lb | −43 lb |

Concept 4 retains an **896 lb energy-based mass floor** as specific power varies. Above approximately **2.10 kW/kg**, that energy floor governs and further power improvements have no pack-weight benefit in this fixed-demand case. The sweep uses the saved model mass and a local change in an input. It does not redo cell selection, cooling, mission energy, or aircraft sizing. [Battery figure](results/02_battery_sizing.png) · [Pack sizing sources](results/battery_sizing_inputs.csv) · [Battery and weight sensitivity](results/battery_sensitivity.csv)

### Battery evidence for the CoDR

- **Concept 1.** The modeled **474 kW** is a result in `Concept_1/Jason_Edits/results/OpenVSP_mission_segments.csv`, under `BatteryPeak_kW`. The later design inputs **300 Wh/kg, 8C and 80% retained capacity** are in `Concept_1/Jason_Edits/Concept1_requirements_template.json`, under `analysis_design`. The original THW5 report also discusses **250 Wh/kg** for the earlier pack estimate. Refer to Hallock and Michal, THW5 reference [11], for the conceptual method and the dependence of deliverable power on state of charge and current limits. The **8C and 300 Wh/kg combination** is a THW5 design target. As a benchmark, magniX publishes **300 Wh/kg and 1C** together for the Samson300 module. Quote the pair if referencing that hardware. [NASA conceptual battery method](https://ntrs.nasa.gov/citations/20240007599) · [magniX Samson300 specifications](https://magnix.aero/batteries)
- **Concept 2.** `Concept_2/Inputs/study_input_register.csv` identifies **200 Wh/kg pack level and 5C peak** as project assumptions. The chosen Molicel P50B reference supplies **18 Wh typical per cell** and **71 g maximum cell mass**. The **190-series by 116-parallel** selection and **396.72 kWh / 4,373 lb** modeled pack come from `Concept_2/Results/Current/concept2_study.json`. Those cell specifications establish the nominal energy arithmetic and reference cell weight. The 200 Wh/kg and 5C pack assumptions still need integrated-pack substantiation. The report also quotes 4,272 lb, 101 lb below the saved weight-model value. [Molicel P50B manufacturer data sheet](https://www.molicel.com/wp-content/uploads/Product-Data-Sheet-of-INR-21700-P50B-80122.pdf)
- **Concept 3.** `Concept_3/Concept3_Debug_Copy/concept3.json` specifies **150 kWh and 250 Wh/kg**. Its `TtpaProp.m` computes energy- and power-based mass floors. The resulting **1,323 lb** is a debug-model calculation. The resized case in the report needs its own documented pack and full-payload closure.
- **Concept 4.** THW5 §5.3 and `Concept_4/THW5_ASSUMPTIONS.md` document **300 Wh/kg and 2 kW/kg** as installed-pack assumptions. The **95% discharge efficiency** is in `concept4_aero_hydro_requirements.json`, and the 10% power sizing margin is used in `run_concept4_lightweight_fixedwing.m`. The **736 kW** demand and **939 lb** pack are outputs of `Concept_4/results/fixedwing_325/summary.json`. Pack-level discharge at the required duration, state of charge, end-of-life condition, and temperature is the evidence needed to substantiate the assumed capability.

## 3. Takeoff gross weight

The weight buildup uses empty aircraft, installed battery, occupants and baggage, and loaded fuel. For Concept 2 and Concept 4 the native empty weight includes the pack, so it is split out before stacking. Empty weight for the Concept 1 stack is calculated from the saved mission total and its documented fuel, pack, and occupants. Rounded components shown below may differ from the exact totals by one pound.

| Concept | Empty excluding pack | Battery | Occupants and baggage | Fuel | Modeled gross buildup | Margin to 12,500 lb |
|---|---:|---:|---:|---:|---:|---:|
| 1 | 6,525 lb | 544 lb | 2,430 lb | 2,625 lb | **12,124 lb** | **+376 lb** |
| 2 | 9,316 lb | 4,373 lb | 2,430 lb | 2,737 lb | **18,856 lb** | **−6,356 lb** |
| 3 | — | — | — | — | Full-payload closure open | — |
| 4 | 7,499 lb | 939 lb | 2,430 lb | 1,574 lb | **12,443 lb** | **+57 lb** |

- **Concept 1** has a 12,490 lb evaluation weight in Table 10. The later 12,124 lb installed mission buildup also has 366 lb of margin to that evaluation weight.
- **Concept 2** was evaluated at 12,000 lb. The 18,856 lb is its unclosed budget, consistent with the report.
- **Concept 3** has a 12,490 lb report evaluation point. Section 6.1 describes the case as without passengers. The debug battery is shown in its own trade and leaves the weight buildup open for this report case.
- **Concept 4** has a 12,490 lb evaluation value in Table 10. The saved 300, 325, and 350 ft² runs close at **12,397, 12,443, and 12,528 lb** respectively. All three use a roughly 939 lb power-governed battery. The 350 ft² case is 28 lb above the team target.

The gross-weight figure carries the battery sensitivity into the buildup by holding the rest of the aircraft and fuel fixed. At **1.8 kW/kg** (10% below baseline), the 325 ft² Concept 4 case moves from **57 lb under** to **47 lb over** the team target. The calculated threshold is about **1.89 kW/kg**, or **5.7% below 2.0 kW/kg**. Concept 2 remains about **5,959 lb over** even with a +10% increase in specific energy. These margins describe the isolated pack trade. [Gross weight figure](results/03_takeoff_gross_weight.png) · [Gross-weight buildup](results/takeoff_gross_weight_buildup.csv) · [Concept 4 pack-power threshold](results/concept4_battery_threshold.csv) · [Concept 4 coupled candidates](results/concept4_coupled_candidates.csv)

## Sources and reproduction

Report references include Table 5 and Sections 2.2–2.4 for Concept 1, Table 6 and Section 3.4 for Concept 2, Tables 7 and 8 and Section 6.1 for Concept 3, and Table 9 and Sections 5.3–5.4 for Concept 4. The updated crosswalk includes Table 10's Cessna 208B EX Amphibian reference, reported mission distances, and the basis retained for each concept. [Report-to-model crosswalk](results/thw5_report_crosswalk.csv) · [Wing baseline data](results/concept_baselines.csv)

The runner reproduces the saved dispatch buildups for Concepts 1, 2 and 4, checks the Concept 1 and 4 pack calculations, and records the Concept 3 debug formula. Run the following from this folder in THW5. The calculation uses standard Python 3.10 or later. The plotting script uses Matplotlib and NumPy.

```powershell
python -B run_trades.py
python -B plot_trades.py
```
