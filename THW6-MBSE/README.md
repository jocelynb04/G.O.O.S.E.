# THW6 MBSE · The Anser

## Open the project

Clone the repository, then double-click [team4_main.prj](../team4_main.prj) in the repository root. The project was verified with MATLAB R2026b. It uses Simulink, System Composer, and Requirements Toolbox.

Opening the project sets the MATLAB paths and runs `startupMBSE.m`. Startup loads the requirements, the architecture model, and the saved test and trade links. For a clean-checkout review, open the project from the new checkout before adding any paths manually.

## Review the design

| What to review | Where to find it |
|---|---|
| Requirements and discipline ownership | [Requirements set](requirements/Requirements_rev.9.slreqx). Open Requirements Editor and look for the **Subteam** custom attribute. |
| Selected physical architecture | [System Composer model](platform/top_level_arch.slx). Open Architecture Views and choose **Anser CoDR Configuration** to see the selected aircraft and its empennage. |
| Design alternatives and rationale | Choose **Anser Components** to see the wing alternatives and the `CoDRTradeOptions` branch. See the [trade-study guide](studies/README.md) for the MATLAB commands, decision sources, and selected options. |
| Verification scope and open items | [Verification evidence](VERIFICATION_EVIDENCE.md) and [rubric evidence](RUBRIC_EVIDENCE.md). |
| Supporting analyses | `src/sizing` contains the mission and constraint analysis. The repository's `code` folder contains the frozen model inputs and supporting discipline code. |

For an end-to-end example, select **STRUCT_01 Wingspan** in Requirements Editor and open its traceability diagram. The saved links connect the requirement to the wing function, selected planform, trade study, and wingspan test.

## Run the verification suite

After opening the project, run this from the MATLAB Command Window.

```matlab
p = currentProject;
results = runtests(fullfile(p.RootFolder, 'THW6-MBSE', 'test'));
table(results)
```

Tests run on demand. The files follow the `test_<reqID>_<description>.m` convention, for example [test_STRUCT_01_wingspan_limit.m](test/test_STRUCT_01_wingspan_limit.m). The last verified run had **20 passing cases, four known failures, and zero incomplete cases**. The four failures cover generator-out climb, maximum sea-level climb, full-payload route fuel margin, and preliminary calm-water liftoff.

## Read the submission exports

- [Requirements report](exports/Anser_Requirements.pdf)
- [Selected component hierarchy](exports/Anser_Component_Hierarchy.pdf)
- [Traceability diagrams](exports/STRUCT_01_Traceability.pdf), starting with the `STRUCT_01` wing chain and including the four CoDR trades and the `PROP_04` supporting test

## CoDR sizing analysis

Open the top-level `team4_main.prj` project, then run:

```matlab
model = ttpa_disciplines(anserSizing.frozenConfig());
mission = anserSizing.concept3_mission_energy(12126, model, CheckLimits=false);
[powerLimits, wingLoadingLimits, conditions] = anserSizing.run_constraints(12126 / model.geom.S_ref, model);
analysis = anserSizing.matchingdiagram();
```

The example mission and scalar constraint checks use the 12,126 lb aircraft budget. The matching diagram uses the design point in the frozen configuration. Use `anserSizing.run_psc_propulsion_study()` to reproduce the CoDR fixed-hardware mass closure and screening results.

The active MBSE sizing functions are under `src/sizing/+anserSizing`. They use the frozen `anser.json` and the existing discipline models and framework under `code/`. The original CoDR analysis remains available at its original entry points.
