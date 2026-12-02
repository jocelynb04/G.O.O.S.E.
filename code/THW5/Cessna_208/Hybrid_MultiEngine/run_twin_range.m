function range=run_twin_range(configPath)
%RUN_TWIN_RANGE Maximum cruise leg at configured payload, speed and altitude.
[root,restorePath]=setup_twin_paths(); %#ok<NASGU>
if nargin<1 || isempty(configPath)
    configPath=fullfile(root,'config','twin_hybrid.json');
end
config=jsondecode(fileread(configPath));
config.segments=json_as_struct_array(config.segments);
cruise=find(string({config.segments.type})=="cruise");
assert(isscalar(cruise),'TwinRange:CruiseCount','Supply exactly one cruise leg.');
parameters=grand_caravan_ex_params();
loading=twin_hybrid_mission(config);
fuel=min(parameters.usable_fuel_lb, ...
    parameters.MTOW_lb-loading.hybrid_empty_lb-config.hybrid.payload_lb);
assert(fuel>0,'TwinRange:Loading','No fuel allowance remains at this payload.');
% A tiny loading tolerance keeps floating-point roundoff below the MTOW cap.
config.hybrid.fuel_loaded_lb=fuel-1e-6;
low=0.01;
config.segments(cruise).distance_nm=low;
best=twin_hybrid_mission(config);
assert(best.feasible,'TwinRange:FixedMission', ...
    'The fixed mission and reserves cannot be completed: %s',best.failure);
high=max(100,config.segments(cruise).ktas);
for attempt=1:20
    config.segments(cruise).distance_nm=high;
    failed=twin_hybrid_mission(config);
    if ~failed.feasible, break; end
    low=high;
    best=failed;
    high=2*high;
end
assert(~failed.feasible,'TwinRange:Unbounded','No failing upper distance found.');
tolerance=0.1;
while high-low>tolerance
    middle=(low+high)/2;
    config.segments(cruise).distance_nm=middle;
    trial=twin_hybrid_mission(config);
    if trial.feasible
        low=middle;
        best=trial;
    else
        high=middle;
        failed=trial;
    end
end
range=struct('cruise_distance_nm',low,'infeasible_distance_nm',high, ...
    'tolerance_nm',tolerance,'payload_lb',config.hybrid.payload_lb, ...
    'fuel_loaded_lb',config.hybrid.fuel_loaded_lb,'cruise_ktas',config.segments(cruise).ktas, ...
    'cruise_altitude_ft',config.segments(cruise).alt_ft,'mission',best, ...
    'limiting_failure',failed.failure,'limiting_segment',failed.failure_segment);
fprintf('Maximum modeled cruise leg %.2f to %.2f nmi at %.0f KTAS / %.0f ft\n', ...
    low,high,range.cruise_ktas,range.cruise_altitude_ft);
fprintf('Payload %.1f lb; fuel loaded %.2f lb; takeoff weight %.2f lb\n', ...
    range.payload_lb,range.fuel_loaded_lb,best.initial_weight_lb);
fprintf('After all reserves and landing: fuel %.3f lb; SOC %.2f%% per side\n', ...
    best.fuel_remaining_lb,100*best.final_soc);
fprintf('Upper-bound failure in %s: %s\n',failed.failure_segment,failed.failure);
out=fullfile(root,'outputs');
if ~isfolder(out), mkdir(out); end
save(fullfile(out,'twin_range_results.mat'),'range');
end
