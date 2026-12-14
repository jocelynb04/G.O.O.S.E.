# G.O.O.S.E. · The Anser

Team 4 · Ground and Oceanic Overwing Shuttle Express

## Mission

The Anser is a nine-passenger amphibious aircraft concept for short-haul travel between coastal communities. It is designed to take off and land on both runways and water, using existing airports and waterways to connect destinations closer to where passengers live and work. The mission is to make coastal travel safe, fast, affordable, and lower-emission.

The selected Conceptual Design Review (CoDR) configuration combines a flying-boat hull, stabilizer floats, a cruciform tail, and series-hybrid distributed electric propulsion. Battery power supports electric-only surface operations, with onboard fuel-powered generation supporting the mission without reliance on shore charging. The CoDR design mission is **1,000 statute miles at 150 KTAS**, carrying nine passengers and two pilots within a **2,430 lb payload and crew allowance**. These are concept design targets and assumptions. See the [verification evidence](THW6-MBSE/VERIFICATION_EVIDENCE.md) for the modeled results and open checks.

## Open the MATLAB project

Double-click [team4_main.prj](team4_main.prj) from the repository root. The project sets the MATLAB paths and loads the requirements, System Composer model, and saved test and trade links. See the [THW6 guide](THW6-MBSE/README.md) for the test command, model views, and submission PDFs.

**Frozen CoDR baseline** · [Model folder](code/CoDR%20Updates/PSC/Concept3_Debug_Copy/1_Anser_Frozen_Model/Anser_380ft2_60ft_Wing_Study) · [Aircraft configuration](code/CoDR%20Updates/PSC/Concept3_Debug_Copy/1_Anser_Frozen_Model/Anser_380ft2_60ft_Wing_Study/anser.json) · [Sizing notes](code/CoDR%20Updates/PSC/Concept3_Debug_Copy/1_Anser_Frozen_Model/Anser_380ft2_60ft_Wing_Study/RANGE_README.md)

## Team

The titles below are from the CoDR introduction slide.

| Team member | CoDR role |
|---|---|
| Meghanareddy Bandlapalli | Team Lead |
| Jason Bradshaw | Chief Engineer |
| Adam Clark | Aerodynamics |
| Deborah Chung | Stability & Controls |
| Dasia Beckham | Structures |
| Rebecca Ahlstrom | Weights |
| Shayla Ashton | Flight Performance |
| Joseph Hurley | Sub-systems |
| Jocelyn Browning | Propulsion |
| Madeline Powell | Cost & Manufacturing |

### Working subteams

| Subteam | Members |
|---|---|
| Propulsion | Jocelyn Browning, Jason Bradshaw. Meghana Bandlapalli is the fallback. |
| Aerodynamics & Hydrodynamics | Adam Clark, Meghana Bandlapalli, Shayla Ashton, Dasia Beckham |
| Stability & Control | Deborah Chung, Adam Clark, Joseph Hurley |
| Structures & Weights | Dasia Beckham, Meghana Bandlapalli, Rebecca Ahlstrom |
| Flight Performance | Shayla Ashton, Jocelyn Browning, Deborah Chung, Madeline Powell |
| Electrical Systems | Joseph Hurley, Jason Bradshaw, Madeline Powell |

The [THW6 requirement ownership table](THW6-MBSE/README.md#requirement-ownership) lists the discipline assigned to each requirement in MATLAB.

## Repository layout

| Folder or file | Contents |
|---|---|
| [`THW6-MBSE/`](THW6-MBSE/) | Requirements, System Composer architecture, MATLAB tests, sizing interfaces, trade studies, and submission exports. |
| [`code/CoDR Updates/`](code/CoDR%20Updates/) | CoDR concept development, sizing and mission analyses, and the frozen baseline used by THW6. |
| [`code/THW5/`](code/THW5/) | Working analyses and alternatives developed for THW5. |
| [`GOOSE_THW5/`](GOOSE_THW5/) | Preserved THW5 submission with its own README, MATLAB analysis in `Code/`, and geometry in `OpenVSP/`. |
| [`code/THW3/`](code/THW3/) | Earlier concept development and preliminary analysis. |
| [`OpenVSP Models/`](OpenVSP%20Models/) | Aircraft geometry and configuration studies in OpenVSP. |
| [`resources/`](resources/) | MATLAB Project metadata for paths, registered files, and startup settings. |
| [`derived/`](derived/) | Generated project data. |
| [`Weights.py`](Weights.py) | Standalone weight-analysis script. |

### THW6 folders

| Folder | Contents |
|---|---|
| [`requirements/`](THW6-MBSE/requirements/) | MATLAB requirement set and discipline ownership. |
| [`platform/`](THW6-MBSE/platform/) | System Composer architecture, hierarchy views, component metadata, and model links. |
| [`test/`](THW6-MBSE/test/) | Requirement verification scripts and their saved Requirements Toolbox links. |
| [`src/`](THW6-MBSE/src/) | Mission, constraint, and discipline analysis. |
| [`studies/`](THW6-MBSE/studies/) | Wing sweep and CoDR trade studies for the tail, fuselage, propulsor layout, and hybrid architecture. |
| [`exports/`](THW6-MBSE/exports/) | Readable requirements, component hierarchy, and traceability PDFs. |
