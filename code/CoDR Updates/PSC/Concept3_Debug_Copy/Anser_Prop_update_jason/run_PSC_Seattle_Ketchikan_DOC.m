function results = run_PSC_Seattle_Ketchikan_DOC(pscFolder,p)
% Live PSC route economics, using the committed Concept3_Debug_Copy API.
% Save beside anser.json and run: results = run_PSC_Seattle_Ketchikan_DOC;
% Optional: results = run_PSC_Seattle_Ketchikan_DOC('C:\path\to\PSC',struct('fare_usd',500));
% No changes to aircraft files. Outputs are diagnostic until validated.
if nargin<1 || isempty(pscFolder), pscFolder=fileparts(mfilename('fullpath')); end
if nargin<2 || isempty(p), p=struct(); end
p=defaults(p,struct('route_nm',590,'load_factor',0.75,'fare_usd',400, ...
 'fuel_price_per_gal',8.65,'fuel_density_lb_per_gal',6.8, ...
 'pilot_hourly_cost_usd',78.65,'maintenance_usd_per_hr',150, ...
 'insurance_usd_per_hr',15,'depreciation_usd_per_hr',85, ...
 'financing_usd_per_hr',30,'oil_and_other_direct_usd_per_hr',10, ...
 'landing_navigation_dock_fees_usd',150,'weight_lb',[], ...
 'cruise_ktas',[],'write_results',true));
assert(p.route_nm>0 && p.load_factor>=0 && p.load_factor<=1 && p.fare_usd>=0);
assert(p.fuel_density_lb_per_gal>0 && p.fuel_price_per_gal>=0);
jsonFile=fullfile(pscFolder,'anser.json');
assert(isfile(jsonFile),'PSC:MissingConfig','Save this file in Concept3_Debug_Copy or pass its full folder path. anser.json not found: %s',jsonFile);
assert(isfile(fullfile(pscFolder,'ttpa_disciplines.m')) && isfile(fullfile(pscFolder,'concept3_mission_energy.m')),'PSC:MissingCode','PSC functions missing.');
oldPath=path; oldFolder=pwd;
restorePath=onCleanup(@() path(oldPath)); %#ok<NASGU>
restoreFolder=onCleanup(@() cd(oldFolder)); %#ok<NASGU>
cd(pscFolder); pscFolder=pwd; jsonFile=fullfile(pscFolder,'anser.json');
addpath(pscFolder,fullfile(pscFolder,'framework'),'-begin');
raw=fileread(jsonFile); repaired=false;
try
 J=jsondecode(raw);
catch originalError
 % Only repair the known missing comma in the linked commit.
 pattern='("_src_battery_discharge_power_limit"\s*:\s*"[^"\r\n]*")([ \t\r\n]+"battery_specific_energy_kwh_per_kg"\s*:)';
 fixed=regexprep(raw,pattern,'$1,$2');
 if strcmp(raw,fixed), rethrow(originalError); end
 J=jsondecode(fixed);
 temporary=[tempname '.json'];
 fid=fopen(temporary,'w'); assert(fid>=0,'Cannot create temporary JSON.');
 fwrite(fid,fixed,'char'); fclose(fid);
 removeTemp=onCleanup(@() delete(temporary)); %#ok<NASGU>
 jsonFile=temporary; repaired=true;
 warning('PSC:JSONRepair','Using temporary copy with missing comma repaired; repository JSON unchanged.');
end
obj=ttpa_disciplines(jsonFile);
if isempty(p.weight_lb), p.weight_lb=J.range_analysis.evaluation_weight_lb; end
p.seats=J.payload_definition.passengers;
assert(p.seats==9 && obj.wts.payload()==2430,'Unexpected PSC payload configuration.');
profiles=["normal_mission","std_mission"];
mission=cell(1,2); rows=struct([]); components=table(); sensitivity=table(); traces=table();
for k=1:2
 obj.miss=MissionProfileReader.read_profile(jsonFile,profiles(k));
 idx=find(string({obj.miss.segments.type})=="cruise");
 assert(isscalar(idx),'Expected exactly one cruise segment.');
 obj.miss.segments(idx).distance_nm=p.route_nm;
 if ~isempty(p.cruise_ktas), obj.miss.segments(idx).ktas=p.cruise_ktas; end
 % CheckLimits=false retains diagnostic trace; it does NOT waive limits.
 r=concept3_mission_energy(p.weight_lb,obj,CheckLimits=false);
 mission{k}=r;
 tr=struct2table(r.trace(:)); tr.Profile=repmat(profiles(k),height(tr),1); traces=[traces;tr]; %#ok<AGROW>
 for pilots=[2 1]
  [row,breakdown]=economics(p,r,pilots,profiles(k),obj.miss.segments(idx).ktas);
  if isempty(rows), rows=row; else, rows(end+1)=row; end %#ok<AGROW>
  components=[components;breakdown]; %#ok<AGROW>
  for fare=350:25:650
   for load=0.50:0.05:1
    revenue=p.seats*fare*load;
    s=table(profiles(k),pilots,fare,load,row.DOC_USD,revenue,revenue-row.DOC_USD,r.feasible, ...
     'VariableNames',{'Profile','Pilots','Fare_USD','LoadFactor','DOC_USD','Revenue_USD','Margin_USD','MissionPowerFeasible'});
    sensitivity=[sensitivity;s]; %#ok<AGROW>
   end
  end
 end
end
results=struct(); results.inputs=p; results.summary=struct2table(rows(:));
results.cost_components=components; results.sensitivity=sensitivity; results.trace=traces;
results.normal_mission=mission{1}; results.reserve_mission=mission{2};
results.json_repaired=repaired; results.config_path=fullfile(pscFolder,'anser.json');
results.rfp_compliance_established=false;
% Same fixed full-payload hardware in both crew scenarios; no aircraft resizing.
bd=obj.wts.OEW_breakdown(p.weight_lb);
results.fuel_budget_lb=min(p.weight_lb-bd.total-obj.wts.payload(),obj.geom.wing_fuel_volume()*obj.wts.rho_fuel);
results.reserve_loaded_fuel_lb=mission{2}.fuel_lb/(1-J.range_analysis.unusable_fuel_fraction);
results.reserve_fuel_mass_screen_pass=results.reserve_loaded_fuel_lb<=results.fuel_budget_lb;
fprintf('\nPSC Seattle-Ketchikan live DOC: %.0f nmi cruise input, %.0f lb evaluation weight\n',p.route_nm,p.weight_lb);
disp(results.summary);
fprintf('Reserve fuel requirement (including unusable fuel): %.1f lb; available budget: %.1f lb\n',results.reserve_loaded_fuel_lb,results.fuel_budget_lb);
for k=1:2
 fprintf('%s: power/energy feasible = %d; reasons: %s\n',profiles(k),mission{k}.feasible,strjoin(mission{k}.reasons,'; '));
end
fprintf('Normal profile = routine DOC proxy; std_mission = reserve-inclusive sensitivity, not routine burn.\n');
fprintf('Water performance, repeat-leg SOC, actual block time and certification remain unverified.\n');
if ~all([mission{1}.feasible mission{2}.feasible]) || ~results.reserve_fuel_mass_screen_pass
 warning('PSC:DiagnosticOnly','Mission power/energy or reserve fuel mass screen failed. Costs are diagnostic only.');
end
if p.write_results
 out=fullfile(pscFolder,'DOC_results',char(datetime('now','Format','yyyyMMdd_HHmmss_SSS')));
 mkdir(out); results.output_directory=out;
 writetable(results.summary,fullfile(out,'summary.csv'));
 writetable(components,fullfile(out,'cost_components.csv'));
 writetable(sensitivity,fullfile(out,'fare_load_sensitivity.csv'));
 writetable(traces,fullfile(out,'mission_trace.csv'));
 keys=fieldnames(p); values=strings(numel(keys),1);
 for i=1:numel(keys), values(i)=string(jsonencode(p.(keys{i}))); end
 writetable(table(string(keys),values,'VariableNames',{'Parameter','Value'}),fullfile(out,'inputs.csv'));
 save(fullfile(out,'results.mat'),'results');
 fprintf('Results: %s\n',out);
end
end

function [row,t]=economics(p,r,pilots,profile,cruise)
h=r.elapsed_min/60; g=r.fuel_lb/p.fuel_density_lb_per_gal;
c=[g*p.fuel_price_per_gal;pilots*p.pilot_hourly_cost_usd*h; ...
 p.maintenance_usd_per_hr*h;p.insurance_usd_per_hr*h;p.depreciation_usd_per_hr*h; ...
 p.financing_usd_per_hr*h;p.landing_navigation_dock_fees_usd;p.oil_and_other_direct_usd_per_hr*h];
doc=sum(c); asm=p.seats*p.route_nm; pax=p.seats*p.load_factor; rev=pax*p.fare_usd;
row=struct('Profile',profile,'Pilots',pilots,'Cruise_KTAS',cruise,'Fuel_lb',r.fuel_lb, ...
 'Elapsed_min',r.elapsed_min,'DOC_USD',doc,'DOC_per_seat_nmi',doc/asm, ...
 'Revenue_USD',rev,'Margin_USD',rev-doc,'BreakEvenLoad',doc/(p.seats*p.fare_usd), ...
 'BreakEvenFare_USD',doc/pax,'MissionPowerFeasible',r.feasible,'MinimumSOC',r.minimum_SOC, ...
 'FinalSOC',r.final_SOC,'Reasons',string(strjoin(r.reasons,'; ')));
names=["Fuel";"Crew";"Maintenance";"Insurance";"Depreciation";"Financing";"Landing/navigation/dock fees";"Oil/other direct"];
t=table(repmat(profile,8,1),repmat(pilots,8,1),names,c,'VariableNames',{'Profile','Pilots','CostComponent','USDPerFlight'});
end
function p=defaults(p,d)
f=fieldnames(d); for i=1:numel(f), if ~isfield(p,f{i}) || isempty(p.(f{i})), p.(f{i})=d.(f{i}); end,end
end
