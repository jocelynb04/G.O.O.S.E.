function analysis = run_concept4()
%RUN_CONCEPT4 Generate the three report candidates and their constraint diagram.
here = fileparts(mfilename('fullpath'));
addpath(here,'-begin');
for area = [300 325 350]
    run_concept4_lightweight_fixedwing(area);
end
analysis = run_concept4_constraint_diagram_style();
end
