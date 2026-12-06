# Anser PSC wing study | 380 ft² and 60 ft span

This study screens a 380-ft² wing with a 60-ft projected span, aspect ratio 9.474, 6.695-ft mean aerodynamic chord, 9.013-ft root chord, and 3.605-ft tip chord. It retains the current eight E800 motor model, two 460-shp turboshafts, 150-kWh battery, and 0.50 lb/shp·hr turbine fuel-consumption assumption. The baseline OpenVSP reference data identifies the original geometry. MATLAB scales the wing in this copy. The OpenVSP file itself still depicts the baseline wing.

## Reproduce the checks

In MATLAB, set this directory as the Current Folder and run:

```matlab
study = run_psc_propulsion_study();
analysis = matchingdiagram();
verify_openvsp_geometry();
```

The mission is 1,000 statute miles at 150 KTAS, with 2,430 lb of payload and crew, a 45-minute reserve, and 2% unusable fuel. The empty-weight estimate uses the existing weight correlations and retains the rest of the airframe and installed hardware. The result still needs a structural and CG update for the smaller wing.

## Mission and matching diagram results

| Quantity or check | Result |
| --- | --- |
| Operating empty weight | 7,661.75 lb |
| Payload and crew | 2,430.00 lb |
| Mission fuel carried | 2,286.42 lb |
| Calculated takeoff weight | 12,378.17 lb, down 109.63 lb from the 420-ft² case under the same assumptions |
| Modeled wing structural weight | 776.95 lb, down 92.61 lb |
| Wing loading and power loading | 32.57 lb/ft² and 11.65 lb/shp |
| Mission power and energy | Passes. Minimum battery SOC is 50.6%. |
| Runway takeoff, preliminary water landing, initial climb, 5,000-ft climb and balked landing | Pass the matching diagram screens. Balked landing governs the shaded envelope at the design point. |
| 150 KTAS at 10,000 ft | The generator-only cruise point needs 452.87 kW DC including accessories versus 516.58 kW available, leaving 12.3% unused. The 85%-power screen is short by 17.2 shaft hp. |
| 180 KTAS at 10,000 ft | Passes the short-duration modeled screen with battery boost. 812.62 shaft hp required and 1,062.09 available. |
| Preliminary water takeoff | 2,821 ft to lift-off against the 2,000-ft target. The dashed line is shown separately and the shaded region follows the other constraints. |

The prior span–chord sweep estimated 1,049 statute miles at 12,490 lb with this geometry. At 12,378.17 lb the result above describes the 1,000-mile loading. The propulsion model uses preliminary power and efficiency assumptions.


## Market route checks on one fuel load

Run `[summary, legs] = run_market_route_study();` from this folder. The three itineraries and statute-mile distances come from the team's Market Analysis slide. The model uses the existing 150-KTAS mission at 10,000 ft, zero wind, a 90% initial battery SOC, and a 30-minute turnaround at each intermediate stop. Fuel and SOC carry forward without refueling or ground charging. Every stop uses its own taxi, takeoff, climb, descent, and landing segments. The full-payload case carries 2,430 lb of payload and crew on every leg, including passenger turnover at that loading.

The routine arrival determines how much fuel and battery charge carry into the next leg. From each leg's departure state, a separate test checks the modeled missed approach and 45-minute reserve. This handles reserve as fuel that must remain available on each leg, with routine fuel burn carried forward. The gross-weight ceiling for the screen is 12,490 lb. At full payload this leaves 2,383.2 lb for fuel.

| Itinerary | Distance | Full-payload result | Single-load option |
| --- | ---: | --- | --- |
| New York City to Washington, DC | 230.0 statute mi | Pass | About 837 lb initial fuel at about 10,702 lb takeoff weight |
| Seattle to Ketchikan to Sitka to Juneau to Skagway | 1,031.1 statute mi | Fails fuel. Requires 2,779.9 lb at the study ceiling. The first reserve shortfall is on Sitka to Juneau. | At most 2,033 lb of payload and crew in this screening case |
| Manila to Cebu City to Siargao to Boracay to Manila | 1,013.9 statute mi | Fails fuel. Requires 2,754.3 lb at the study ceiling. The reserve shortfall occurs on Boracay to Manila. | At most 2,058 lb of payload and crew in this screening case |

The reduced-payload cases use the same gross weight and trade payload for fuel. Each passes the modeled power and energy limits and retains less than 1 lb above the modeled fuel requirement after rounding. These are screening limits. The route distances are rounded slide values entered as cruise distances. Taxi, ascent, descent and turnaround times are accounted for separately. This study leaves routing and wind, route-specific alternates, CG after passenger turnover, and water takeoff distance to separate checks.


## Water and runway takeoff

The matching diagram retains the Roskam runway ground-roll relation and adds a separate water takeoff curve. Both use the current study's 2,000-ft distance input and sea-level conditions. The runway uses the takeoff-flap, gear-down configuration. The water model uses takeoff flaps, gear up, calm water, and zero wind. Its endpoint is lift-off from the surface. The chart shows this preliminary curve dashed and shades the region defined by the other constraints. The study still evaluates the preliminary water-takeoff result. Next semester's Rhino and Orca hull design and hydrodynamic analysis will inform the final water-takeoff curve.

**Runway:** The existing calculation solves S_ground = 4.9 TOP + 0.009 TOP², then sets (W/P)_max = TOP × sigma × CL_max / (W/S). At the design point, its minimum shaft power is about 741 shaft hp.

**Water:** The method follows Diehl's force balance in NACA TN 643. For speed V, shaft power P, and aircraft weight W, the calculation uses:

- Lift-off speed V_LO = 1.10 × sqrt[2(W/S)/(rho CL_max)]. The 1.10 multiplier is a study assumption. Air drag is D_air = 0.5 rho V² S C_D using the gear-up takeoff polar, with C_L held at CL_max/1.10².
- Water resistance R_water rises linearly from zero to its peak at 0.40 V_LO and falls linearly to zero at lift-off. Nominal peak resistance is 0.25 W. Herrmann's NACA TM 426 describes historical peak water resistance at about 35–45% of takeoff speed and 20–30% of gross weight. The profile uses those historical values as a starting point. It has no Anser-specific tow-test or CFD calibration.
- The eight 5-ft propellers use a combined ideal disk area A. With induced speed v_i, thrust is T = 2 rho A v_i (V + v_i) and disk power is T(V + v_i). The model assigns 75% of shaft power to the disks as a preliminary loss allowance. A measured low-speed thrust curve would replace this assumption.
- Net acceleration is a(V) = g[T(V,P) − D_air(V) − R_water(V)]/W. Water-run distance is the integral of V/a(V) from rest to lift-off, and run time is the integral of 1/a(V). If net thrust reaches zero before lift-off, the model treats that power setting as unable to complete the run. For each wing loading on the chart, MATLAB integrates the run with the trapezoidal rule and uses bisection to find the minimum delivered shaft power P_req that reaches lift-off within 2,000 ft. It converts that requirement to the plotted power-loading limit with (W/P_SL)_max = (W/P_req) × (P_available/P_SL). Here P_SL is the installed peak motor rating and P_available is the shaft power the battery can supply after accessory demand and motor/inverter losses, capped at P_SL. This puts the dashed curve and the aircraft design point on the same installed-power basis.

At the candidate design point the nominal water model estimates lift-off at 76.3 kt after 2,821 ft and 38.5 seconds. The nominal water run uses 991.3 shaft hp available from the battery and would require 1,154.7 shaft hp to reach lift-off in 2,000 ft. This is a preliminary calm-water estimate. Obstacle clearance requires its own calculation.

- Walter S. Diehl, *A Study of Flying-Boat Take-Off*, NACA TN 643, 1938. Force balance, integration over speed, and a piecewise-linear total-resistance approximation. [NASA technical report](https://ntrs.nasa.gov/citations/19930081387)
- H. Herrmann, *Seaplanes: Floats and Hulls, Part I*, NACA TM 426, 1927. Historical resistance curves and hump-speed and hump-resistance ranges. [NASA technical memorandum, takeoff section](https://ntrs.nasa.gov/api/citations/19930090794/downloads/19930090794.pdf#page=11)
- NASA Glenn Research Center, *Propeller Thrust*. Ideal actuator-disk momentum relation. [NASA propeller thrust derivation](https://www1.grc.nasa.gov/beginners-guide-to-aeronautics/propeller-thrust/)

## Turboshaft and turbogenerator evidence

- EASA lists the certified Rolls-Royce 250-C28B at **373 kW (about 500 shp) maximum continuous** at sea-level ISA static conditions. Its published dry engine mass is **108 kg**. This supports the scale of the 460-shp target. The study retains its generic engine mass and still needs an installed engine performance map. [EASA type certificate data sheet IM.E.109, sections 5 and 6](https://www.easa.europa.eu/sites/default/files/dfu/C28%20series%20TCDS%20issue%204.pdf#page=7)
- Safran reports a first bench test of its Arrano-based **600-kW electrical** TG600 for Electra's EL9. This supports the feasibility of aircraft turbogeneration in this power class. Safran's announcement describes a development and production program. [Safran TG600 announcement, July 15, 2026](https://www.safran-group.com/pressroom/electra-and-safran-reach-development-and-production-agreement-tg600-turbogenerator-power-el9-hybrid-2026-07-15)
- Electra reports that its smaller EL-2 Goldfinch, which uses eight distributed electric motors, flew in hybrid-electric mode in November 2023. [Electra EL-2 flight report](https://electra.aero/news/worlds-first-hybrid-electric-estol-flight)

To substantiate Anser's 15% headroom at 10,000 ft, an installed engine and generator pair must provide at least **532.8 kW combined continuously** at the design condition. At the assumed 95% generator and 98% rectifier efficiencies, that requires about **286 kW (384 shp) per turboshaft** at the generator input. Selection also depends on installed mass, fuel consumption, shaft torque and speed, and cooling. The cited aircraft and engine data support the sizing case. The 10,000-ft output and the resulting margin come from the Anser model.

## E800 references for citation

1. Evolito. *E800 Electric Engine*. Manufacturer specifications, including the 110 kW continuous rating at 2,000 rpm and 28.3 kg dry-unit weight. [Product page](https://evolito.aero/products/e800/).
2. Evolito. *Evolito submits type certificate application for E800 Electric Engine on Electra’s EL9 aircraft*. July 17, 2026. [Manufacturer announcement](https://evolito.aero/news/evolito-submits-type-certificate-application-for-e800-electric-engine-on-electras-el9-aircraft/).
3. Electra. *Electra Selects Evolito to Supply Electric Engines for the EL9 Ultra Short Hybrid-Electric Aircraft*. October 13, 2025. Architecture reference for eight distributed propellers. [Airframer announcement](https://electra.aero/news/electra-selects-evolito-to-supply-electric-engines).
