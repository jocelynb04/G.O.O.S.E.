# Concept 2 matching diagram

Minimal standalone package for reproducing the latest local CoDR Concept 2 matching diagram. Copy this folder's contents into `code/CoDR Updates/Concept_2/` in the repository, preserving the directories below.

## Run

Open MATLAB with this folder as the Current Folder, then run:

```matlab
[files,data] = run_concept2_matching_diagram('visible',true);
```

MATLAB R2025b was used for verification. The runner sets its own analysis path. Outputs are written to `Results/Cruise150KTAS_Coupling650_20261202/MatchingDiagram/`: PNG, vector PDF, editable FIG, curve CSV and MATLAB data.

## Files to keep

```text
Concept_2/
  run_concept2_matching_diagram.m
  setup_concept2.m
  Analysis/                  required MATLAB model functions and classes
  Inputs/                    three active JSON input files
  Results/
    Cruise150KTAS_Coupling650_20261202/
      concept2_study.mat      compact assessed-candidate snapshot
  Documentation/
    MATCHING_DIAGRAM_METHOD.md
```

Keep the MAT snapshot: the diagram reconstructs source contexts and the assessed aircraft from it. It contains the same values read by the original diagram runner, with unused mission traces, closure history and duplicate results removed. This package reproduces the saved candidate; it does not contain the full weight-sizing entry point or audit suite. Changing input files alone does not generate a newly sized candidate. Use the full sizing project to assess a changed design and export an updated snapshot.

## Included candidate

Nominal cruise is 150 KTAS. The assessed candidate weighs 13,318.94 lb, with 420.92 ft2 wing area, 54.28-ft span and 205.20-kWh installed battery. Its calculated mass budget is 14,921.36 lb, so weight closure is not established. The matching diagram shades static reference power/geometry checks, not a fully feasible aircraft.

No backups, legacy studies, audit outputs, supplier PDFs or old result folders are required. The generated MatchingDiagram output directory can be omitted from GitHub; MATLAB recreates it.

Package prepared December 4, 2026. The standalone check resets MATLAB's path before running this copied package. `MANIFEST.csv` records the packaged files and their SHA-256 hashes.
