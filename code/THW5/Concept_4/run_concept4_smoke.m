function out = run_concept4_smoke()
here = fileparts(mfilename('fullpath'));
J = jsondecode(fileread(fullfile(here,'Concept4_reference_aircraft.json')));
A = jsondecode(fileread(fullfile(here,'Concept4_integration_assumptions.json')));
p = SeaplaneProp_Concept4(J);
g = SeaplaneGeom(J,p);
a = SeaplaneAero_Concept4(J,g);
h = SeaplaneHydro_Concept4(J,g,a);
w = SeaplaneWeights(J,g,p);
R = J.rfp_performance_requirements;
W = J.sizing.W_TO_guess_lbf;
drag = a.drag_breakdown(struct('alt_ft',R.cruise_capability_density_altitude_ft, ...
    'ktas',R.required_cruise_capability_ktas));
buoyancy = h.buoyancy_screen(W);
try
    mission = Concept4Mission(J,g,a,p,A);
    mission_probe = mission.run(W,'std_mission',true);
catch ME
    mission_probe = struct('status','INFEASIBLE','reason',ME.message);
end
out = struct('wingspan_ft',g.b,'S_ref_ft2',g.S_ref, ...
    'CD0_clean',drag.CD0_total,'OEW_lb',w.OEW(W), ...
    'payload_lb',w.payload(),'buoyancy',buoyancy,'mission_probe',mission_probe);
disp(out);
end
