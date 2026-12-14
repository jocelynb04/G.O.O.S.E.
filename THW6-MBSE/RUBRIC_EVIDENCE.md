# THW6 rubric evidence

## Requirement details

Keep the requirement descriptions and rationales reviewed by the team. Record acceptance criteria and methods explicitly when the owning discipline resolves the open items.

| Requirement | Current evidence | Detail needed before full verification |
|---|---|---|
| STRUCT_01 | The frozen model provides the projected wingspan. The test compares it to the strict 65 ft bound. | None for the span limit. The wing trade evaluates design choices separately. |
| FUNC_01 | Runway and calm-water takeoff screens are linked to the narrower takeoff requirements. | Cover takeoff and landing on both surfaces in the verification plan. Capture applicable operating conditions and a separate calm-water landing acceptance case from the RFP. |
| PERF_02 | The cruise check uses the modeled fuel system and battery assist. | Confirm whether the accepted interpretation is reaching 180 KTAS in the cruise segment, as discussed by the team. Capture the agreed interpretation in the verification plan. |
| PERF_04 | The 450 ft/min criterion is specified at MTOW and MSL ISA. | Define the critical loss-of-thrust case from the power and thrust architecture. Identify common causes, allowable battery contribution, and how control and climb are evaluated. |
| PERF_05 | The requirement specifies a 30-minute turnaround. | Resolve the 2035 RFP versus 2036 requirement date with the owner. Verify the full turnaround with documented task times, dependencies and fuel transfer assumptions. |
| PERF_09 | The frozen aerodynamic model has configuration-specific lift limits. | Define the accepted configuration and weight/CG matrix, including any omitted or intermediate configurations, before claiming a complete stall-speed determination. |
| PROP_04 | The scheduled mission can check zero generator dispatch and zero fuel burn for modeled taxi, takeoff and landing. | Define the water-operation envelope and evidence for feasibility and emissions. The takeoff and landing mission schedules are preliminary. The RFP also calls out smog-related emissions. |
| SAFE_01–SAFE_04 | Hull geometry and the RFP buoyancy and flooding conditions identify what must be assessed. | Use actual watertight volume below the cabin floor, compartment boundaries, flooded equilibrium, and exit elevations. Bounding-box displacement is insufficient. |
| SAFE_20 | Engine cooling is identified as a requirement. | Define allowable temperatures, operating conditions, and an analysis or test procedure using the selected hardware limits. |
| WDC_01–WDC_03 | The model has wingtip-float geometry and the requirements give heel and wind thresholds. | Demonstrate flotation and righting capability over the required conditions with the hull, floats, and wind loads. |
| STRUCT_02–STRUCT_04 | The RFP supplies the seat, armrest and aisle limits. | Evaluate those limits on a dimensioned cabin layout. Outer fuselage dimensions do not establish cabin fit. |

Sources are the team RFP, `requirements/Requirements_rev.9.slreqx`, and the tracked frozen Anser configuration and sizing analysis. See [verification evidence](VERIFICATION_EVIDENCE.md) for the supported performance screens and prior results.

## Ownership

Use the CoDR introduction slide (slide 2) as the source for the discipline names. Ownership is assigned to the group responsible for maintaining the requirement and its evidence. For requirements crossing disciplines, the group coordinates with the other affected groups. The slide supplies group names. The individual requirement assignments are proposed project assignments.

## STRUCT_01 and the wing trade

`STRUCT_01` traces to the span-related function, the 380 ft² / 60 ft selected planform, the wing trade script, and the wingspan verification test. The selected design has **5 ft of margin** against the strict 65 ft limit. The earlier 420 ft² / 63.756 ft archived case also clears that limit, with about **1.24 ft of margin**. The original study archive includes 30 span/area cases, and `wing_planform_trade` returns the entire archive as its second output. The default table compares the selected baseline and the earlier reference. Historical range and weight come from the archived sweep. See [study sources](studies/README.md).

## Traceability diagram

The rubric awards one point for including a diagram. The pasted rubric does not specify a diagram per requirement. Use the `STRUCT_01` item-level diagram to show the wing chain. For project-wide inspection, open `team4_main.prj` and run the native Requirements Toolbox diagram from the requirement set.

```matlab
rs = slreq.find(Type="ReqSet", Name="Requirements_rev.9");
slreq.generateTraceabilityDiagram(rs)
```

For a targeted view, right-click the requirement in Requirements Editor and select **View Traceability Diagram**. A set-level view shows saved links. Verification results and requirements awaiting evidence are easier to review in the Requirements Editor or Traceability Matrix. See the [MathWorks traceability diagram documentation](https://www.mathworks.com/help/slrequirements/ug/visualize-links-with-a-traceability-diagram.html).
## Physical decomposition and metadata

Open `platform/top_level_arch.slx` and select **Anser CoDR Configuration** in Architecture Views. The empennage contains horizontal and vertical tail surfaces. The frozen model places the horizontal tail **4.03 ft** above the fin root, about **35.2%** of fin height. It gives the horizontal tail **87.73 ft²** of area and **18.87 ft** of span, and the vertical tail **82.73 ft²** of area and **11.46 ft** of span. These parameters describe the frozen geometry. Control-surface detail and evidence for full-envelope controllability remain open.

The `AnserCoDR` profile provides source and role information, typed geometry, gear stations, propulsion architecture and counts, battery capacity and state of charge, and propeller geometry. The existing `AnserWing` profile carries the wing planform quantities. The component descriptions and source properties identify gaps where the team has no detailed design data yet.

## CoDR decision links

Open **Anser Components** to see the `CoDRTradeOptions` branch. It records the alternatives, published weighted scores, selected flags, and native links to the MATLAB decision matrices and relevant requirements. The selected physical component also links to the matrix for its decision.

| Decision | Selected option | Relevant requirement links |
|---|---|---|
| Tail configuration | Cruciform | `DC_01` |
| Fuselage configuration | Flying boat | `FUNC_01`, `WDC_01` |
| Propulsor layout | Distributed | `PERF_04`, `PROP_02` |
| Hybrid architecture | Series | `PROP_01`, `PERF_02` |

The trade links show how the criteria informed the design. The separate MATLAB tests and discipline analyses provide verification evidence. The current suite has **20 passing tests, four known failures, and zero incomplete tests**. The additional passing `test_PROP_04_surface_operation_fuel_burn` is linked as supporting evidence for the modeled dispatch check.

