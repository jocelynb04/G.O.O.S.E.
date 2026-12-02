# Dependency audit and removed files

The reference workflow loads `Concept4_reference_aircraft.json` and `Concept4_integration_assumptions.json`. Its study runner calls the fixed-wing sizing and fixed-wing constraint runners. Both use the common aircraft classes, capability and mission helpers. Historical replay uses the JSON snapshots and the retained historical summaries. The historical battery tests still load the published-in-repository `results/fixedwing_*/summary.json`. The historical variable-area solver and plotting function have separate entry points.

The audit searched the repository for static and string references, inspected MATLAB input/output construction and test fixtures, and checked the figure provenance. No active runtime file loader points to the removed artifacts.

| Removed path relative to Concept 4 | Purpose | Reason and replacement |
| --- | --- | --- |
| `Concept4GeometryAdapter.m` | Constructor forwarding adapter | No caller. Use `SeaplaneGeom(J,prop)`. |
| `Concept4Constraints.m` | Dispatch wrapper for constraints | No caller. Use `c4_reference_capability` or the historical `matching_envelope_C4` as appropriate. |
| `sizing_pass.m` | Forwarded a legacy sizing pass | No caller. The historical solver calls its `sizing_pass` method directly. |
| `sizing_mainloop.m` | Forwarded the legacy iteration loop | The sole caller, `run_concept4_sizing`, now calls `solver.run()` with the same defaults. |
| `results/constraints_12500/concept4_constraint_final_candidates.fig` | Superseded editable candidate plot | The archived final constraint figure and source candidate tables cover the historical record. |
| `results/constraints_12500/concept4_constraint_final_candidates.png` | Superseded rendering of that plot | The archived final constraint figures and source candidate tables are retained. |

A temporary office owner file was already shown as deleted when this work began. It had no MATLAB consumer. The previous `concept4_aero_hydro_requirements.json` remains because the shared seat-mile cost script reads it by name. The older classroom reference and unique historical output sets remain. The sibling `Concept_4.zip` lies outside this task and was left in place.

`run_concept4_historical_fixedwing` restores the validated 300/325/350-ft² calculation against the preserved inputs and keeps its new outputs under `results/legacy_reproduction`. The older variable-area sizing reproduction remains available via `run_concept4_sizing`.
