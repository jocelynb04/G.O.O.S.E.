% Load the Anser requirements and saved test links.
slreq.load("Requirements_rev.9.slreqx");
slreq.load("test_STRUCT_01.m");
slreq.load("test_WGHT_01.m");
slreq.load("test_WGHT_02.m");
slreq.load("test_SAFE_05.m");
slreq.load("test_SAFE_06.m");
slreq.load("test_PERF_01.m");
slreq.load("test_PERF_02.m");
slreq.load("test_PROP_01.m");
slreq.load("test_WDC_01.m");
slreq.load("test_WGHT_03.m");
slreq.load("test_PERF_03.m");

slreq.load("test_GPERF_02.m");
slreq.load("test_WPERF_05.m");
slreq.load("test_PERF_04.m");
slreq.load("test_PERF_05.m");
slreq.load("test_PERF_10.m");

% Load the Anser wing architecture and its RFLP traceability links.
load_system("top_level_arch");
slreq.load("top_level_arch.slx");
slreq.load("wing_planform_trade.m");

% Load the additional CoDR decision evidence and the surface-phase check.
slreq.load("tail_configuration_trade.m");
slreq.load("fuselage_configuration_trade.m");
slreq.load("propulsor_layout_trade.m");
slreq.load("hybrid_architecture_trade.m");
slreq.load("test_PROP_04.m");
