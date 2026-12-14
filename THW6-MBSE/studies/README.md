# CoDR trade studies

Open `team4_main.prj`, then run the MATLAB functions below from the Command Window. Each returns the alternative scores, criterion weights and ratings, and the selected-configuration inputs. Run with no output arguments to display the results and rationale.

| MATLAB entry point | Original decision source | Selected option |
|---|---|---|
| `wing_planform_trade` | Tracked `wing_span_area_sweep.csv`, original wing sizing sweep | 380 ft² area and 60 ft projected span |
| `tail_configuration_trade` | Team 4, *Conceptual Design Review*, submitted slide 28 | Cruciform |
| `fuselage_configuration_trade` | Team 4, *Conceptual Design Review*, submitted slide 29 | Flying boat |
| `propulsor_layout_trade` | Team 4, *Conceptual Design Review*, submitted slide 30 | Distributed |
| `hybrid_architecture_trade` | Team 4, *Conceptual Design Review*, submitted slide 31 | Series |

Slides 28–31 supply the recorded ratings and weights for all alternatives. The scripts sum each option's ratings multiplied by their criterion weight fractions and check the results against the published totals. Use the submitted **Team 4_ Conceptual Design Review.pdf** for the original matrices. These are recorded design-decision scores. Engineering performance predictions for the rejected options require their own models.

The selected configuration inputs come from the tracked [frozen Anser JSON](../../code/CoDR%20Updates/PSC/Concept3_Debug_Copy/1_Anser_Frozen_Model/Anser_380ft2_60ft_Wing_Study/anser.json), loaded through `anserSizing.frozenConfig`. This includes fuselage dimensions, cruciform tail geometry, motor and generator counts, and battery capacity. The earlier Git studies under `code/THW3/Trade Studies` and `code/THW5/CoDR_Aircraft_Parameters` use their own cases and inputs. The four CoDR matrix scripts use the submitted slides for the final ratings.
