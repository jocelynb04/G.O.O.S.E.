# GOOSE THW5

> **Note:** This repository was created after all THW5 edits were completed to provide a straightforward, organized repository. For the original comment history, please refer to the [original G.O.O.S.E. repository](https://github.com/jocelynb04/G.O.O.S.E.), which was shared for THW3.
> Authors: Rebecca Ahlstrom, Shayla Ashton, Meghanareddy Bandlapalli, Dasia Beckham, Jason Bradshaw, Jocelyn Browning, Deborah Chung, Adam Clark, Joseph Hurley, and Madeline Powell.

MATLAB analysis code and OpenVSP geometry models for the GOOSE senior design team's THW5 amphibious aircraft study. The repository supports comparison of conventional and hybrid Caravan configurations with four proposed aircraft concepts through constraint diagrams, preliminary sizing, and mission fuel and energy analysis.

## Repository structure

```text
GOOSE_THW5/
|-- OpenVSP/                         Aircraft geometry models (.vsp3)
|-- Code/
|   |-- Comparison aircraft/
|   |   |-- Conventional 208b/
|   |   |-- Ampaire Hybrid/
|   |   `-- Twin-Hybrid/
|   |-- Concept 1/
|   |-- Concept 2/
|   |-- Concept 3/
|   `-- Concept 4/
`-- README.md
```

Each analysis folder contains its run functions, supporting MATLAB code, and required JSON configuration files.

## Requirements

- **MATLAB:** the code was checked using R2026b.
- **Aerospace Toolbox:** used by Concepts 1 and 2.
- **OpenVSP:** needed to open and inspect the `.vsp3` geometry models.

The MATLAB runs use the included JSON inputs. OpenVSP models can be opened separately for geometry inspection; OpenVSP does not need to be running to execute the MATLAB analyses.

## Running the MATLAB cases

1. Open MATLAB and set **Current Folder** to the individual case folder listed below.
2. Enter its run command in the Command Window.
3. Review the displayed figures, Command Window output, and returned results.

Run one case at a time. Several cases use the same MATLAB class and function names, so use a fresh MATLAB session when switching cases. Add paths through the case's own setup/run functions rather than adding the entire `Code` folder recursively.

### Comparison aircraft

| Case folder under `Code/Comparison aircraft/` | Mission analysis | Constraint diagram |
| --- | --- | --- |
| `Conventional 208b` | `mission = run_caravan();` | `constraints = run_constraint_analysis();` |
| `Ampaire Hybrid` | `mission = run_eco_caravan();` | `constraints = run_eco_constraint_analysis();` |
| `Twin-Hybrid` | `mission = run_twin_hybrid();` | `constraints = run_twin_constraint_analysis();` |

The conventional case represents the Grand Caravan EX Amphibian. The hybrid cases evaluate a single AMP-H570 installation and a twin installation, respectively. Keep `Twin-Hybrid` and `Ampaire Hybrid` together in `Comparison aircraft`: the twin case uses shared functions and reference inputs from the Ampaire folder.

### Aircraft concepts

| Case folder under `Code/` | Configuration | Main run command |
| --- | --- | --- |
| `Concept 1` | Multi-engine flying boat with a T-tail | `report = run_concept1_constraints();` |
| `Concept 2` | Multi-engine floatplane with a conventional tail | `result = run_concept2_study();` |
| `Concept 3` | Flying boat with distributed propulsion and a V-tail | `result = run_concept3();` |
| `Concept 4` | Floatplane with distributed propulsion and a cruciform tail | `analysis = run_concept4();` |

- **Concept 1:** the main run evaluates the design point, produces the constraint diagram, and calculates mission diagnostics. To generate only the constraint diagram, use `analysis = concept1_matchingdiagram();`.
- **Concept 2:** the main run evaluates the trial aircraft, mission fuel and battery requirements, and motor/turbine constraints. To display the plots as well as save them, use `result = run_concept2_study('plot_visible',true);`.
- **Concept 3:** the main run produces the constraint diagram with comparison-aircraft references and the selected design-point marker, then returns mission energy results. Use `matchingdiagram()` for the constraint curves alone. Mission status and diagnostic messages are available in `result.mission.feasible` and `result.mission.reasons`.
- **Concept 4:** the main run calculates the 300, 325, and 350 ft2 wing-area candidates, generates their summary files, and draws the constraint diagram. Run this entry first so the diagram has the candidate summaries it requires.

For example, from the repository root:

```matlab
cd(fullfile('Code','Concept 2'))
result = run_concept2_study('plot_visible',true);
```

## Outputs and inputs

| Case | Default output location within its case folder |
| --- | --- |
| Comparison aircraft | `outputs/` for constraint-diagram exports; mission results are returned and displayed |
| Concept 1 | `results/` |
| Concept 2 | `Results/Current/` |
| Concept 3 | Figure windows and the returned `result` structure |
| Concept 4 | `results/fixedwing_300/`, `results/fixedwing_325/`, `results/fixedwing_350/`, `results/constraints_12500/`, and `results/thw5_final/` |

Runs create output directories as needed. Depending on the case, exports include figures, CSV tables, JSON summaries, and MATLAB data files. Re-running a case can replace files in its output folders.

Aircraft geometry parameters, propulsion assumptions, mission definitions, and constraint settings are stored in each case's JSON files. Concept 2 keeps its inputs in `Inputs/`; the comparison cases use `config/`. Keep these inputs and supporting subfolders with their run files.

## OpenVSP models

The `OpenVSP/` folder contains six aircraft geometry files:

| Model file | Aircraft |
| --- | --- |
| `AmphibiousSeaplane_Concept1_NoPayload.vsp3` | Concept 1 flying boat |
| `Cessna208(Orig) - Final(Original).vsp3` | Conventional Caravan comparison aircraft |
| `Cessna208(Orig) - FinalHybird) - Copy.vsp3` | Hybrid Caravan comparison geometry |
| `Concept_2.vsp3` | Concept 2 floatplane |
| `concept3v2.vsp3` | Concept 3 distributed-propulsion flying boat |
| `Seaplane_Concept04.vsp3` | Concept 4 distributed-propulsion floatplane |

To view a model, launch OpenVSP, select **File > Open**, and choose its `.vsp3` file from `OpenVSP/`. The models provide the aircraft layouts for inspecting lifting surfaces, fuselage or hull, floats, and propulsion installation geometry. Check the model's unit settings before interpreting dimensions or exporting geometry measurements.

Changes to a `.vsp3` file do not automatically update the MATLAB JSON inputs. Update the relevant analysis inputs when incorporating geometry changes into a new analysis run.
