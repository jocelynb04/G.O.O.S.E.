# THW6-MBSE
Organization for RFLP mappings:

/requirements - holds the Mathworks requirement editor file containing all requirements

/platform - holds the decomposition of PSC from system composer

/test - gets numbers from disciplines and makes sure requirements are met

/src - engineering analysis code

  /sizing - mission and constraint analysis 
  
  /disciplines - code to actually compute numbers 
  
    /aerodynamics
    
    /propulsion
    
    /weights
    
    /structures
    
    /stability_control
    
    /subsystems
    
    /performance
    
    /cost

/studies - holds trade studies

/exports - readable deliverables (requirements export, component heiarchy overview, traceability diagram)
  

See [Verification evidence and sources](VERIFICATION_EVIDENCE.md) for the CoDR test results, assumptions, and open verification items.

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
