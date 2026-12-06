# Anser PSC propulsion study | Evolito E800

This study copy evaluates eight Evolito E800 electric engines in the Anser PSC's existing series-hybrid architecture. Use it for preliminary sizing and review with the propulsion team. The original PSC project is the baseline.

## What this copy models

- Eight E800 dry units at **28.3 kg each**, totaling **226.4 kg (499 lb)**. The dry unit includes the inverter and propeller bearing. The model continues to count propellers separately. The motor and inverter mass together increased by about **71 lb** from the generic 900-hp sensitivity.
- The aircraft power caps are **900 hp peak** and **765 hp continuous** total, or **83.9 kW peak** and **71.3 kW continuous** per shaft at equal sharing. These caps come from the PSC study. Evolito publishes **110 kW continuous at 2,000 rpm**, **800 N·m transient torque**, and **3,000 rpm maximum speed**.
- The study uses two **425-hp** generator engines, the **150-kWh** battery and its **800-kW** discharge limit, the **420-ft²** OpenVSP wing, and the existing propeller efficiency, drag, and electrical efficiency assumptions. The published dry mass is the hardware-specific input to the mission calculation. The current propulsion model still estimates efficiency and source availability.
- The copied matching diagram uses **11,726 lb**, the rounded result of the fixed-hardware weight balance. The range sweep retains the original **12,490-lb** grid ceiling.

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
| Takeoff weight | **11,726 lb**, below the 12,500-lb team limit |
| Modeled empty weight and loaded fuel | **7,580 lb** empty and **1,716 lb** loaded fuel |
| Full-payload mission power and energy | Passes the current simulation. Peak climb is **729 hp** against **765 hp continuous**. Peak electric go-around is **881 hp** against **900 hp peak**. |
| Battery during the mission | Peak discharge is **712 kW** against **800 kW**. Minimum SOC is **54.0%** against a **20%** floor. |
| Water takeoff and landing | Both pass the ground-roll surrogate checks. Water distance and obstacle clearance require separate verification. |
| Diagram climb and balked-landing checks | The initial climb, 5,000-ft climb, and balked-landing demonstrations pass. The 5,000-ft check assumes all engines operating. |
| **150-KTAS cruise at 10,000 ft, 85% setting** | **Fails**. **537 hp required** and **506 hp available**. |
| **180-KTAS cruise at 10,000 ft, 85% setting** | **Fails**. **807 hp required** and **506 hp available**. |

The cruise diagram applies the 85% setting to modeled sustained shaft power. The mission dispatch can use full modeled generator output. These two rules explain how the 150-KTAS mission can pass its power and energy checks while the 150-KTAS diagram screen fails. The diagram's generator power remains the binding cruise limit.

For hardware review, the open items are the E800 torque and RPM match with the PSC's five-foot propellers, DC bus compatibility at go-around, installed cooling and nacelle clearances, marine environment protection, and the resulting installed weight and drag. The current study also leaves failure-case performance and airframe installation approval open.

## References for citation

1. Evolito. *E800 Electric Engine*. Manufacturer specifications, including the 110 kW continuous rating at 2,000 rpm and 28.3 kg dry-unit weight. [Product page](https://evolito.aero/products/e800/).
2. Evolito. *Evolito submits type certificate application for E800 Electric Engine on Electra’s EL9 aircraft*. July 17, 2026. [Manufacturer announcement](https://evolito.aero/news/evolito-submits-type-certificate-application-for-e800-electric-engine-on-electras-el9-aircraft/).
3. Electra. *Electra Selects Evolito to Supply Electric Engines for the EL9 Ultra Short Hybrid-Electric Aircraft*. October 13, 2025. Architecture reference for eight distributed propellers. [Airframer announcement](https://electra.aero/news/electra-selects-evolito-to-supply-electric-engines).
