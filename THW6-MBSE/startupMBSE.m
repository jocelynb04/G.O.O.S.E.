% Load the Anser requirements and saved test links.
slreq.load("Requirements_rev.9.slreqx");
slreq.load("test_STRUCT_01_wingspan_limit.m");
slreq.load("test_WGHT_01_passenger_and_pilot_loads.m");
slreq.load("test_WGHT_02_passenger_baggage.m");
slreq.load("test_SAFE_05_ifr_reserve_energy.m");
slreq.load("test_SAFE_06_balked_landing.m");
slreq.load("test_PERF_01_full_payload_range.m");
slreq.load("test_PERF_02_battery_assisted_cruise.m");
slreq.load("test_PROP_01_operation_without_shore_charging.m");
slreq.load("test_WDC_01_wingtip_float_geometry.m");
slreq.load("test_WGHT_03_commuter_design_bounds.m");
slreq.load("test_PERF_03_climb_at_10000_ft.m");

slreq.load("test_GPERF_02_runway_takeoff.m");
slreq.load("test_WPERF_05_calm_water_liftoff.m");
slreq.load("test_PERF_04_critical_thrust_loss_climb.m");
slreq.load("test_PERF_05_turnaround_time.m");
slreq.load("test_PERF_10_sea_level_climb.m");

% Load the Anser wing architecture and its RFLP traceability links.
load_system("top_level_arch");
slreq.load("top_level_arch.slx");
slreq.load("wing_planform_trade.m");

% Load the additional CoDR decision evidence and the surface-phase check.
slreq.load("tail_configuration_trade.m");
slreq.load("fuselage_configuration_trade.m");
slreq.load("propulsor_layout_trade.m");
slreq.load("hybrid_architecture_trade.m");
slreq.load("test_PROP_04_surface_operation_fuel_burn.m");
