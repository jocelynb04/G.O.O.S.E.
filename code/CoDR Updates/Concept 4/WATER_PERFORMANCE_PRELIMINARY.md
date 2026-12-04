# Concept 4 preliminary water performance

At 12,101.7 lb on the fixed 279-ft² wing, **both 2,000-ft water distances remain unverified**. At the nominal sensitivity point, takeoff needs at least **885 ft** to reach **92.8 KTAS** in the idealized water-run calculation. The nominal **99.2-KTAS** landing approach uses **954 ft** on a straight 3° path from 50 ft. At **80.1 KTAS** touchdown, the remaining **1,046 ft** would require a mean **0.272 g** net deceleration to rest if all of it were available for the water run. The 8750 floats fail the separate reserve-buoyancy screen by **5,303 lb**. The 13000 pair has **2,228 lb** of full-displacement margin after an estimated **485-lb** system weight increase.

The audit uses the saved 0.45-BSFC sizing state, sea-level ISA, calm freshwater, zero wind and current, gear retracted, zero generator output for the electric takeoff, and estimated gross weight for both maneuvers. See the [status table](results/water_performance_preliminary/summary.csv) and [plots](results/water_performance_preliminary/water_distance_screens.png).

## Water resistance by regime

| Regime | Available method and data |
|---|---|
| Displacement | Existing static displacement, draft, and waterplane screens. A dynamic estimate needs wetted geometry at draft and trim plus residuary/wave resistance. ITTC-1957 can estimate the friction term once wetted area and reference length are available. |
| Hump | Use a matched tow-test resistance surface versus speed, supported weight and trim, or a geometry-resolved estimate validated against those data. NACA TN 716 demonstrates sensitivity to deadrise and forebody length. Its tested hulls provide method evidence. Transferring their coefficients to either Wipline hull would require a geometry and loading comparison. |
| Planing | Existing simplified Savitsky method solves wetted length using the residual water load, a prescribed trim, and 12° model deadrise. Pressure drag and ITTC friction are included. Actual step transition, equilibrium pitch, spray, and porpoising need separate evidence. |
| Landing touchdown and deceleration | Use a landing-specific supported-load and trim schedule and resistance measurements through planing, hump, and displacement. Touchdown attitude, flare, transient loading, and idle/reverse propeller forces determine applicability. |

For a 0.60 wing lift coefficient, the planing solver accepts sampled points at **47.5–81.5 kt** at 3° trim, **39.5–81.5 kt** at 4°, and **34.0–81.5 kt** at 5°. These windows describe the code's correlation checks. The upper edge is the beam speed coefficient limit \(C_V=V/\sqrt{gb}\le13\). The solver also checks wetted-length and Reynolds limits. At 80 kt, the three trims produce **1,042 / 946 / 978 lbf** of water resistance. The [planing CSV](results/water_performance_preliminary/planing.csv) also varies wing lift coefficient from 0.4 through 0.8 to show sensitivity to aerodynamic unloading. The validity window ends below the modeled takeoff-flap stall speed at the baseline weight.

## Takeoff equations and electric budget

The ideal bound takes \(T\le550P_{shp}/V\), with no opposing force, and integrates \(dx=(W/g)V\,dV/T\). The bound is \((W/g)V_{LO}^3/(3\cdot550P_{shp})\) for an aircraft accelerating from rest in calm water. It spends no distance on static thrust limits, drag, rotation, or obstacle climb. With the same 990-shp electric cap, \(V_{LO}=1.0,1.1,1.2\) times the **84.37-KTAS** takeoff-flap stall speed gives **665, 885, 1,149 ft**, respectively. Rotation at these speeds requires separate evidence.

The aggregate electric limit is **990 shp**, set by the **809.65-kW** DC pack cap through the modeled inverter and motor efficiencies. The motor continuous and peak limits are **1,305.84** and **1,536.29 shp**. After taxi, modeled SOC is **84.27%**, leaving **79.07 kWh** deliverable to the bus above the 15% floor, equivalent to **5.86 min** at the cap on energy alone. The saved 900-shp, two-minute budget draws **736.05 kW**, uses **24.54 kWh** at the bus, and ends at **62.78% SOC**. Installed power duty and battery thermal limits remain open.

The conditional run integration uses \(a=g(T-D_{air}-R_{water})/W\), \(dt=dV/a\), and \(dx=V\,dV/a\), reversing the net force sign during deceleration. It requires complete force schedules and flags nonpositive acceleration or deceleration. Installed thrust should come from a propeller map or static and forward-speed tests at the supplied shaft power. The actuator-disk sensitivity function solves \(P_{disk}=2\rho A v_i(V+v_i)^2\) and \(T=P_{disk}/(V+v_i)\). Total usable disk area and shaft-to-disk losses are undocumented, so there is no numerical disk-thrust curve for Concept 4. Nacelle diameter supplies no propeller diameter evidence.

The conditional obstacle calculation uses \(L=W\cos\gamma\), \(T-D=W\sin\gamma\), and \(x_{50}=50/\tan\gamma\) at constant supplied liftoff speed. It checks electric power and computes bus energy and SOC from the combined running time. Its instantaneous transition is optimistic. A baseline number requires valid thrust, liftoff speed and rotation data.

## Landing and matching diagram

The landing screen uses 1.30 times the modeled landing stall speed for a provisional stabilized approach margin. The FAA handbook calls for the aircraft's recommended stabilized approach speed, full flap for normal landing, and a flare to step contact. The 1.30 factor, touchdown range of 1.00–1.10 stall speed, and 2.5–4° straight-path sweep are engineering sensitivities pending a Concept 4 flight procedure. For 50 ft, the straight-path horizontal distance is \(50/\tan|\gamma|\). At 1.05 stall-speed touchdown, the residual flare-plus-water budget varies from **855 to 1,285 ft**, with **0.333 to 0.221 g** mean deceleration needed to stop if flare occupies none of that budget. The calculation uses \(V_{TD}^2/(2g x_{water})\). Actual approach, flare, and deceleration remain conditional on an installed aircraft and landing endpoint procedure.

The approved matching diagram uses a fixed-area weight sweep from **10 to 60 lb/ft²**. The new sweep samples those same wing loadings, and the baseline remains at **43.38 lb/ft²**. Takeoff and landing distance fields requiring physical data remain blank. The plotted ideal lower bound is not a water-distance power-loading constraint. The approved diagram's 75-KIAS provisional stall screen and balked-landing climb demonstration evaluate different criteria. The diagram and its source were left untouched. The source contains existing unresolved merge markers, so the comparison uses the saved diagram and CSV.

For the 13000, swapping the published total system weights at fixed payload and fuel gives **12,586.7 lb**, about **87 lb above** the team target, with **2,228 lb** of full-displacement margin. The current geometry-only estimate has a separate pontoon parasite drag component of **0.00838** versus **0.00658** for the 8750 at 180 KTAS and 10,000 ft. Neither coefficient supplies water resistance. The 13000 needs separate step and hull geometry, loads, trim, resistance, and installed flotation eligibility. Twin Otter published distances apply to that installation.

## Run and sources

Run `out = run_concept4_water_screen()` in MATLAB for a read-only result. Pass a new output directory under this Concept 4 folder for CSV and PNG export. Conditional calculations are in `c4_water_run.m`, `c4_water_disk_thrust.m`, `c4_water_takeoff.m`, and `c4_water_landing.m`.

- Planing and preplaning methods. [Savitsky 1964](https://doi.org/10.5957/mt1.1964.1.4.71) · [Savitsky and Brown 1976](https://doi.org/10.5957/mt1.1976.13.4.381) · [NACA TN 716](https://ntrs.nasa.gov/api/citations/19890067905/downloads/19890067905.pdf)
- Friction and thrust methods. [ITTC resistance-test guidance](https://www.ittc.info/media/8007/75-02-02-02.pdf#page=8) · [NASA propeller momentum theory](https://www.grc.nasa.gov/WWW/k-12/VirtualAero/BottleRocket/airplane/propth.html)
- Landing practice and float specifications. [FAA seaplane handbook, normal landing](https://www.faa.gov/sites/faa.gov/files/regulations_policies/handbooks_manuals/aviation/seaplane_handbook/faa-h-8083-23-3.pdf#page=23) · [Wipaire 13000](https://www.wipaire.com/wipline-floats/wipline-13000-floats/)
