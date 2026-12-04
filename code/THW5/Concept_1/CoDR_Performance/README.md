# CoDR performance study for Concept 1

The revised Concept 1 flying boat requires **2,625 lb of modeled dispatch fuel** for the 869 nmi design mission with 2,430 lb of occupants and baggage. Its estimated takeoff weight with this fuel and the installed battery is **12,124 lb**, leaving **366 lb** against the 12,490 lb design weight. Both estimates depend on the current drag, propulsion and battery assumptions.

## Mission fuel and battery performance

The design mission uses 180 KTAS at 10,000 ft ISA, an approach followed by a balked landing, and a 45-minute reserve loiter at 120 KTAS and 4,000 ft. The route distance is assigned to cruise. Climb and descent distance receive no range credit. Dispatch fuel covers the complete modeled reserve sequence through the final landing.

| Fuel measure | Concept 1 design mission |
|---|---:|
| Fuel through an uneventful first landing | 2,352 lb |
| Additional fuel for the modeled missed approach, reserve and final landing | 272 lb |
| Total dispatch fuel | 2,625 lb (392 US gal at 6.7 lb/gal) |
| Cruise fuel, including cruise recharge | 2,210 lb (458 lb/hr average) |
| Fuel used for cruise and reserve recharge, included in dispatch total | 32.4 lb |
| Total dispatch fuel per cruise nmi | 3.02 lb/nmi |

Electric water takeoff uses **15.8 kWh** at a modeled peak of **474 kW**. The 74.1 kWh nameplate pack weighs about 544 lb at the 300 Wh/kg target. At 80% retained capacity it has 59.3 kWh and assumes an 8C discharge rating. It draws and replenishes 35.1 kWh over the dispatch sequence. Modeled SOC is 96.0% at departure and arrival, with a 69.4% minimum. That energy balance supports the no-ground-charging design goal when the modeled recharge is available. Water taxi, hotel loads, thermal management and fuel-tank installation remain open.

## Matched Cessna 208B comparison

Use the team's conventional **Cessna 208B Grand Caravan EX Amphibian**, with the 867-shp PT6A-140 and a published maximum takeoff weight of 9,062 lb. The common mission uses 300 nmi at 150 KTAS and 10,000 ft ISA, 800 lb of total carried load including crew and baggage, and 45 minutes of loiter at 120 KTAS and 4,000 ft after a missed approach. These shared conditions are analysis choices. Each airplane carries the modeled fuel for that mission at its own solved dispatch weight. Both calculations use zero wind. [Textron Aviation Grand Caravan EX Amphibian specifications](https://cessna.txtav.com/turboprop/grand-caravan-ex)

| Metric | Concept 1 | Cessna 208B EX Amphibian |
|---|---:|---:|
| Calculated departure weight | 8,763 lb | 7,817 lb |
| Trip fuel through first landing | 659 lb | 823 lb |
| Additional fuel in the dispatch case | 235 lb | 219 lb |
| Dispatch fuel | **893 lb** | **1,042 lb** |
| Dispatch fuel per cruise nmi | 2.98 lb/nmi | 3.47 lb/nmi |
| Average cruise fuel flow | 277 lb/hr, including recharge | 269 lb/hr |

The base model gives Concept 1 a **14.3% dispatch fuel reduction** on this leg and **3.1% higher cruise fuel flow**. The Caravan's inherited start, taxi, takeoff and landing fractions account for about 180 lb of its base dispatch burn. Concept 1 models electric takeoff and landing with a recharge penalty, and omits water taxi. Halving the Caravan's ground-phase allowances reduces the modeled advantage to about 56 lb, or 5.9%. Setting those allowances to zero as a sensitivity bound reverses the ranking by about 35 lb. A matched floatplane fuel record is needed to quantify the operational difference.

The Caravan has **657 lb of fuel mass available at MTOW** with the full 2,430 lb load, before any center-of-gravity or loading checks. The 869 nmi screen requires **2,158 lb** at 150 KTAS, already below the 180 KTAS Concept 1 requirement. The implied fuel deficit is about **1,501 lb**. Textron publishes 164 KTAS maximum cruise and 813 nmi maximum range under its published performance basis. [Textron Aviation Float Operations](https://specialmissions.txtav.com/en/float-operations.aspx)

## Flight and water performance at the design point

Margins use the Concept 1 requirements in the revised THW5 model. Concept 1 results are calculated at 12,490 lb. Sea-level field estimates assume ISA and calm water. Published Caravan maxima appear for context.

| Metric | Concept 1 model | THW5 threshold and modeled margin | Caravan published |
|---|---:|---|---:|
| Cruise at 10,000 ft ISA | 755 shp at 180 KTAS before recharge | 797 shp with full 30 kW DC charging against an assumed 1,500 shp available | 164 KTAS maximum cruise |
| Sea-level best climb | 2,593 ft/min | ≥2,000 ft/min · +593 ft/min | 1,212 ft/min maximum |
| Best climb at 10,000 ft ISA | 2,498 ft/min | ≥500 ft/min · +1,998 ft/min | — |
| Sea-level OEI best climb | 853 ft/min | ≥450 ft/min · +403 ft/min | — |
| Water takeoff over a 50 ft obstacle | 1,733 ft | ≤2,000 ft · 267 ft remaining | 3,271 ft |
| Water landing to stop | 1,938 ft from 50 ft | ≤2,000 ft · 62 ft remaining | 2,004 ft, obstacle height unconfirmed |
| Land landing from 50 ft | 1,495 ft | ≤2,000 ft in the THW5 screen · 505 ft remaining | — |

Concept 1 water liftoff speed is approximately 59 KTAS. The 64.50 ft projected span has 0.50 ft of margin. Wipaire reports 3,270 ft over a 50 ft obstacle for water takeoff with 8750 floats, consistent with Textron's rounded 3,271 ft. Water and land distances for the flying boat use a low-fidelity resistance or braking coefficient. The current model provides no land takeoff distance. [Textron Aviation Float Operations](https://specialmissions.txtav.com/en/float-operations.aspx) · [Wipaire Wipline 8750 performance](https://wipaire.com/wipline-floats/wipline-8750-floats/)

## Trades that affect the concept decision

| Design trade | Modeled impact | Why it matters for CoDR |
|---|---|---|
| Cruise speed versus fuel and trip time | At 165 KTAS, save 240 lb and add 26 min of cruise. At 150 KTAS, save 437 lb and add 58 min. | Both slower points miss the current 180 KTAS requirement. The travel-time value of 180 KTAS determines whether to retain it in a requirements trade. |
| Clean drag and turbine fuel consumption | Raising clean zero-lift drag 10% adds 193 lb. Raising BSFC 10% adds 232 lb. A simultaneous 10% increase adds 444 lb, putting the buildup 78 lb over design weight. | The full-payload mission is sensitive to drag and engine map accuracy. These are engineering perturbations at fixed geometry and evaluation weight. |
| Water landing margin | At nominal landing CLmax of 2.6, water deceleration can fall from 0.150 to about 0.139 before reaching 2,000 ft. At nominal deceleration, CLmax can fall to about 2.43. | High-lift and hull deceleration evidence are necessary to support the short-water-field claim. The thresholds vary one assumption at a time. |
| Turbine assist availability | At full-weight early return without recharge, immediate assist supplies 303 shp at peak and leaves about 40% SOC after the balk. With a 10-second delay, modeled motor demand reaches 848 shp and battery demand reaches 700 kW, versus 574 shp and 474 kW installed limits. | The current architecture needs immediate assist in the modeled case. A purely electric balk needs the same higher peak. Turbine readiness and the emissions interpretation for an assisted balk remain open. |

## Verification and limits of the comparison

- The Python run checks the revised VSP3 geometry hash after normalizing Git line endings. Design dispatch fuel agrees with the archived MATLAB ledger to about 0.00002 lb. All 11 segment fuel values, clean CD0, battery capacity, charging fuel, and minimum SOC pass the archived-value checks. The current MATLAB launch was blocked by licensing-service error 5202.
- The Caravan power-balance model predicts about 184 KTAS at 10,000 ft and 1,652 ft/min maximum sea-level climb, versus published maxima of 164 KTAS and 1,212 ft/min. The cruise conditions underlying the published maximum are unspecified. These discrepancies and the unverified ground fractions limit what the mission comparison can establish. [Textron Aviation Grand Caravan EX Amphibian specifications](https://cessna.txtav.com/turboprop/grand-caravan-ex)
- Concept 1 uses a clean parabolic drag polar, fixed propeller efficiencies, and constant turbine BSFC of 0.621 lb/(shp·hr). Available shaft power is held flat with altitude in the THW5 model. The Caravan model uses 0.65 lb/(shp·hr), density-based power lapse and a lumped float drag increment. The climb screens assume all modeled rated power is available at the specified condition. The OEI screen adds stopped-prop drag and uses half turbine rating. Directional control, feathering and actual installation or altitude derate require additional evidence.
- Cruise fuel is integrated over changing aircraft weight. Climb fuel comes from excess power and the time to gain altitude. Both missions use fixed fractions for descent. The reserve comparison screens the same loiter time, speed and altitude. The Caravan uses a proxy for the missed-approach transition and Concept 1 models a powered 3% balk from the water. The model predicts energy and weight margin under these assumptions. It leaves tank volume, real turnaround, crosswind and sea-state performance unverified.

## Reproduce the analysis

From `code/THW5/Concept_1/CoDR_Performance`, use Python 3.10 or later. CSV generation uses the standard library. Figure generation uses Matplotlib.

```powershell
python -B analyze_performance.py
python -B plot_performance.py
```

The runner reads the revised `Jason_Edits` requirements JSON, OpenVSP snapshot inputs and saved weight breakdown, and the stock `Cessna_208` requirements and benchmark inputs. If the baseline design changes, refresh the saved model results before rerunning the archived-value verification.

- [Matched mission fuel and ground-assumption sensitivity](results/matched_mission_fuel.png)
- [Cruise thrust required and available](results/cruise_thrust.png)
- [Concept 1 fuel sensitivity](results/concept1_fuel_trade.png)
- [Mission comparison](results/mission_comparison.csv) and [segment fuel and battery trace](results/mission_segments.csv)
- [Performance checks](results/performance_checks.csv), [water sensitivity](results/water_performance_sensitivity.csv) and [early-return assist cases](results/early_return_assist.csv)
- [Fuel sensitivity data](results/fuel_sensitivity.csv), [Caravan ground-fuel sensitivity data](results/caravan_ground_fuel_sensitivity.csv), [cruise curve data](results/cruise_curves.csv) and [archived model comparisons](results/archived_model_check.csv)
