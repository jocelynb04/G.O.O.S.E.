# Anser PSC propulsion study | Two 460-shp turboshafts

This study copy increases the two fuel-burning turboshafts from 425 to 460 shaft horsepower (shp) each at sea level. It builds on the Evolito E800 study copy and retains eight E800 electric motors. The turboshafts spin generators that supply the DC bus during cruise. The electric motors drive the propellers, and the battery supplies the modeled electric takeoff and go-around.

## What this copy models

- Eight E800 dry units at **28.3 kg each**, totaling **226.4 kg (499 lb)**. The dry unit includes the inverter and propeller bearing. The model continues to count propellers separately. The motor and inverter mass together increased by about **71 lb** from the generic 900-hp sensitivity.
- The aircraft power caps are **900 hp peak** and **765 hp continuous** total, or **83.9 kW peak** and **71.3 kW continuous** per shaft at equal sharing. These caps come from the PSC study. Evolito publishes **110 kW continuous at 2,000 rpm**, **800 N·m transient torque**, and **3,000 rpm maximum speed**.
- The study uses two **460-shp** turboshafts, the **150-kWh** battery and its **800-kW** discharge limit, and the **420-ft²** OpenVSP wing. The generator model retains the preliminary ISA altitude lapse and 95% generator and 98% rectifier efficiencies. The engine and generator masses scale with rated power under the existing model.
- The matching diagram uses **11,834 lb**, the rounded result of the fixed-hardware weight balance. The range sweep retains the **12,490-lb** grid ceiling.

## Reproduce the checks

Open this folder as the MATLAB Current Folder in a fresh session and run:

```matlab
study = run_psc_propulsion_study();
analysis = matchingdiagram();
verify_openvsp_geometry();
tests = runtests('Concept3RangeTest.m');
```

The study runner solves gross weight from modeled operating empty weight, payload, and mission fuel. It then evaluates the mission and constraint flags independently. The mission uses **1,000 statute miles at 150 KTAS**, **2,430 lb of payload and crew**, a **45-minute reserve**, and **2% unusable fuel**.

## Results at the calculated takeoff weight

| Check | Result |
| --- | --- |
| Takeoff weight | **11,834 lb**, up **108 lb** from the 425-shp E800 case and below the 12,500-lb team limit |
| Modeled empty weight and loaded fuel | **7,681 lb** empty and **1,723 lb** loaded fuel |
| Full-payload mission power and energy | Passes the current simulation. Peak climb is **735 hp** against **765 hp continuous**. Peak electric go-around is **887 hp** against **900 hp peak**. |
| Battery during the mission | Peak discharge is **717 kW** against **800 kW**. Minimum SOC is **56.1%** against a **20%** floor. |
| Runway takeoff ground roll | **Passes** the 2,000-ft runway screen. |
| Water takeoff run | **Exceeds 2,000 ft** with the nominal hull profile. **2,439 ft** at 900 hp. |
| Water landing | Passes the existing preliminary landing screen. |
| Diagram climb and balked-landing checks | The initial climb, 5,000-ft climb, and balked-landing demonstrations pass. The 5,000-ft check assumes all engines operating. |
| **150-KTAS cruise at 10,000 ft, 85% setting** | **Passes**. **540 shaft hp required** and **548 shaft hp available**. |
| **180-KTAS maximum-speed check at 10,000 ft** | **Passes the modeled power screen**. **810 shaft hp required** and **900 shaft hp available** with full turbogenerator output and battery boost. |

At 150 KTAS and 10,000 ft, the modeled generator output is **516.6 kW DC** and demand is **438.5 kW DC** including 6 kW of accessories. This leaves **15.1%** of full modeled generator output unused. The study retains the 85% sustained-power screen for 150 KTAS. The mission dispatch can use full modeled generator output.

For the separate 180-KTAS check, the matching diagram uses a 100% power setting. The model combines generator output and available battery discharge, accounts for accessories and electrical losses, and caps shaft output at the 900-hp motor peak rating. At 180 KTAS the battery supplies about 138 kW to balance level-flight drag. The level acceleration estimate from 150 to 180 KTAS is about 55 seconds at peak motor output, with a 210-kW battery contribution and 3.4 kWh of stored battery energy used. It uses the 11,834-lb takeoff weight, 10,000-ft altitude, constant modeled propeller efficiency and the mission's minimum battery SOC of 56.1% as the starting point. Estimated ending SOC is 53.2%. These results use the model's peak rating. The installed E800 torque, RPM and thermal limits must support that rating for the estimated duration.

For hardware review, the open items are the E800 torque and RPM match with the PSC's five-foot propellers, DC bus compatibility at go-around, installed cooling and nacelle clearances, marine environment protection, and the resulting installed weight and drag. The current study also leaves failure-case performance and airframe installation approval open.

## Water and runway takeoff

The matching diagram retains the Roskam runway ground-roll relation and adds a separate water takeoff curve. Both use the current study's 2,000-ft distance input and sea-level conditions. The runway uses the takeoff-flap, gear-down configuration. The water model uses takeoff flaps, gear up, calm water, and zero wind. Its endpoint is lift-off from the surface. The chart shows this preliminary curve dashed and shades the region defined by the other constraints. The study still evaluates the preliminary water-takeoff result. Next semester's Rhino and Orca hull design and hydrodynamic analysis will inform the final water-takeoff curve.

**Runway:** The existing calculation solves S_ground = 4.9 TOP + 0.009 TOP², then sets (W/P)_max = TOP × sigma × CL_max / (W/S). At the design point, its minimum shaft power is about 613 hp.

**Water:** The method follows Diehl's force balance in NACA TN 643. For speed V, shaft power P, and aircraft weight W, the calculation uses:

- Lift-off speed V_LO = 1.10 × sqrt[2(W/S)/(rho CL_max)]. The 1.10 multiplier is a study assumption. Air drag is D_air = 0.5 rho V² S C_D using the gear-up takeoff polar, with C_L held at CL_max/1.10².
- Water resistance R_water rises linearly from zero to its peak at 0.40 V_LO and falls linearly to zero at lift-off. Nominal peak resistance is 0.25 W. Herrmann's NACA TM 426 describes historical peak water resistance at about 35–45% of takeoff speed and 20–30% of gross weight. The profile uses those historical values as a starting point. It has no Anser-specific tow-test or CFD calibration.
- The eight 5-ft propellers use a combined ideal disk area A. With induced speed v_i, thrust is T = 2 rho A v_i (V + v_i) and disk power is T(V + v_i). The model assigns 75% of shaft power to the disks as a preliminary loss allowance. A measured low-speed thrust curve would replace this assumption.
- Net acceleration is a(V) = g[T(V,P) − D_air(V) − R_water(V)]/W. Water-run distance is the integral of V/a(V) from rest to lift-off, and run time is the integral of 1/a(V). If net thrust reaches zero before lift-off, the model treats that power setting as unable to complete the run. For each wing loading on the chart, MATLAB integrates the run with the trapezoidal rule and uses bisection to find the minimum delivered shaft power P_req that reaches lift-off within 2,000 ft. It converts that requirement to the plotted power-loading limit with (W/P_SL)_max = (W/P_req) × (P_available/P_SL). Here P_SL is the installed peak motor rating and P_available is the shaft power the battery can supply after accessory demand and motor/inverter losses, capped at P_SL. This puts the dashed curve and the aircraft design point on the same installed-power basis.

The 11,834-lb design point uses a 420-ft² wing and eight motors with a 900-hp combined peak cap. The water model draws shaft power from the battery and deducts accessory demand before applying the motor limit. It predicts lift-off at **71 kt**, with resistance peaking near **28 kt**. The sensitivity below varies peak resistance alone.

| Assumed peak water resistance | Run at 900 hp | Minimum power for 2,000 ft |
| --- | ---: | ---: |
| 20% of weight | 1,875 ft | 870 hp |
| 25% of weight, nominal | 2,439 ft | 978 hp |
| 30% of weight | 6,923 ft | 1,104 hp |

The nominal model takes **36.1 seconds** to reach lift-off at 900 hp and exceeds the distance target by **439 ft**. The mission energy ledger still schedules takeoff independently at 850 hp for two minutes. The water model predicts **2,866 ft** when evaluated at that scheduled 850 hp. The mission ledger's power and energy pass does not establish water takeoff distance. Hull resistance versus speed, low-speed propeller thrust, takeoff trim, and the allowable peak-power duration are the inputs needed to substantiate the result. Obstacle clearance starts after lift-off and requires its own calculation.

- Walter S. Diehl, *A Study of Flying-Boat Take-Off*, NACA TN 643, 1938. Force balance, integration over speed, and a piecewise-linear total-resistance approximation. [NASA technical report](https://ntrs.nasa.gov/citations/19930081387)
- H. Herrmann, *Seaplanes: Floats and Hulls, Part I*, NACA TM 426, 1927. Historical resistance curves and hump-speed and hump-resistance ranges. [NASA technical memorandum, takeoff section](https://ntrs.nasa.gov/api/citations/19930090794/downloads/19930090794.pdf#page=11)
- NASA Glenn Research Center, *Propeller Thrust*. Ideal actuator-disk momentum relation. [NASA propeller thrust derivation](https://www1.grc.nasa.gov/beginners-guide-to-aeronautics/propeller-thrust/)

## Turboshaft and turbogenerator evidence

- EASA lists the certified Rolls-Royce 250-C28B at **373 kW (about 500 shp) maximum continuous** at sea-level ISA static conditions. Its published dry engine mass is **108 kg**. This supports the scale of the 460-shp target. The study retains its generic engine mass and still needs an installed engine performance map. [EASA type certificate data sheet IM.E.109, sections 5 and 6](https://www.easa.europa.eu/sites/default/files/dfu/C28%20series%20TCDS%20issue%204.pdf#page=7)
- Safran reports a first bench test of its Arrano-based **600-kW electrical** TG600 for Electra's EL9. This supports the feasibility of aircraft turbogeneration in this power class. Safran's announcement describes a development and production program. [Safran TG600 announcement, July 15, 2026](https://www.safran-group.com/pressroom/electra-and-safran-reach-development-and-production-agreement-tg600-turbogenerator-power-el9-hybrid-2026-07-15)
- Electra reports that its smaller EL-2 Goldfinch, which uses eight distributed electric motors, flew in hybrid-electric mode in November 2023. [Electra EL-2 flight report](https://electra.aero/news/worlds-first-hybrid-electric-estol-flight)

To substantiate Anser's 15% headroom at 10,000 ft, an installed engine and generator pair must provide at least **515.8 kW combined continuously** at the design condition. At the assumed 95% generator and 98% rectifier efficiencies, that requires about **277 kW (371 shp) per turboshaft** at the generator input. Selection also depends on installed mass, fuel consumption, shaft torque and speed, and cooling. The cited aircraft and engine data support the sizing case. The 10,000-ft output and the resulting margin come from the Anser model.

## E800 references for citation

1. Evolito. *E800 Electric Engine*. Manufacturer specifications, including the 110 kW continuous rating at 2,000 rpm and 28.3 kg dry-unit weight. [Product page](https://evolito.aero/products/e800/).
2. Evolito. *Evolito submits type certificate application for E800 Electric Engine on Electra’s EL9 aircraft*. July 17, 2026. [Manufacturer announcement](https://evolito.aero/news/evolito-submits-type-certificate-application-for-e800-electric-engine-on-electras-el9-aircraft/).
3. Electra. *Electra Selects Evolito to Supply Electric Engines for the EL9 Ultra Short Hybrid-Electric Aircraft*. October 13, 2025. Architecture reference for eight distributed propellers. [Airframer announcement](https://electra.aero/news/electra-selects-evolito-to-supply-electric-engines).
