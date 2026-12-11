function r = concept3_mission_energy(W_TO,obj,options)
%CONCEPT3_MISSION_ENERGY Explicit series-hybrid phase fuel/SOC accounting.
% Electrical-only phases forbid generator operation. No ground charging.
% Constants are preliminary schedules in JSON, not validated water performance.
arguments
 W_TO (1,1) double {mustBePositive,mustBeFinite}
 obj (1,1) struct
 options.CheckLimits (1,1) logical = true

 % Use gear up for the nominal mission and gear down for sensitivity checks.
 options.BalkedLandingConfiguration (1,1) string {mustBeMember(options.BalkedLandingConfiguration, ...
     ["landing_flaps_gear_up", "landing_flaps_gear_down"])} = "landing_flaps_gear_up"
 options.InitialSOC (1,1) double = NaN

 % Failure screens apply for entire simulated mission
 options.FailedGenerators (1,1) double {mustBeInteger, mustBeNonnegative} = 0
 options.FailedMotors (1,1) double {mustBeInteger, mustBeNonnegative} = 0

 % Drag increment for the particular failed propeller state. Generator
 % failure alone doesn't imply a stopped propeller
 options.FailedPropellerDragCD0 (1,1) double {mustBeFinite, mustBeNonnegative} = 0
 options.ChargeTargetSOC (1,1) double = NaN
 options.HeadwindKTAS (1,1) double {mustBeFinite} = 0
end
A=obj.mission_assumptions;p=obj.prop;profile=obj.miss;

assert(options.FailedGenerators <= p.n_generators, 'PSC:GeneratorCount', 'Too many failed generators.');
assert(options.FailedMotors <= p.n_motors, 'PSC:MotorCount', 'Too many failed motors.');

operatingGenerators = p.n_generators - options.FailedGenerators;
motorFraction = (p.n_motors-options.FailedMotors) / p.n_motors;

chargeTarget = options.ChargeTargetSOC;
if isnan(chargeTarget)
    chargeTarget = p.battery_initial_soc;
end

assert(isfinite(chargeTarget) && ...
    chargeTarget >= p.battery_min_soc && ...
    chargeTarget <= p.battery_max_soc, ...
    'PSC:ChargeTarget', 'Charge target is outside the SOC limits.');

soc=p.battery_initial_soc;if isfinite(options.InitialSOC),soc=options.InitialSOC;end
assert(soc>=p.battery_min_soc && soc<=p.battery_max_soc,'C3:InitialSOC','Initial SOC outside limits.');
energy=p.battery_capacity_kwh*A.capacity_retention;
assert(energy>0,'C3:Capacity','Battery usable capacity must be positive.');
W=W_TO;rows=struct([]);fuel=zeros(1,numel(profile.segments));weights=W_TO;
reasons=strings(0,1);elapsed=0;peakDischarge=0;peakCharge=0;
for k=1:numel(profile.segments)
 s=profile.segments(k);kind=string(s.type);h=s.alt_ft;cfg='clean';eta=p.eta_p_climb;
 electric=any(kind==["taxi","takeoff","approach","balked_landing","landing"]);
 roc=0;v=A.climb_ktas;
 switch kind
  case 'taxi',duration=A.taxi_min;hp=A.taxi_hp;v=0;
  case 'takeoff'
      duration=A.takeoff_min;
      v = 0;
      availableHP = p.available_shaft_hp(p.battery_discharge_bus_limit_kw(), A.accessory_kw);
      hp= A.takeoff_power_fraction_of_available * availableHP;
  case 'landing',duration=A.landing_min;hp=A.landing_hp;v=0;
  case 'climb'
   h0=0;if k>1,h0=profile.segments(k-1).alt_ft;end
   roc=A.climb_fpm;duration=(h-h0)/roc;hp=NaN;
  case 'balked_landing'
   h0=0;if k>1,h0=profile.segments(k-1).alt_ft;end
   roc=A.balked_climb_fpm;v=A.approach_ktas;duration=(h-h0)/roc;hp=NaN;cfg=options.BalkedLandingConfiguration;
  case {'cruise', 'alternate_cruise'}
      v=s.ktas;
      groundSpeed = v - options.HeadwindKTAS;
      assert(groundSpeed > 0, 'PSC:Groundspeed', 'Headwind must be smaller than cruise TAS');

      duration=60*s.distance_nm/groundSpeed;
      hp=NaN;
      eta=p.eta_p_cruise;
  case 'reserve_cruise'
      % Time-based reserve at the selected normal cruise speed
      v = s.ktas;
      duration = s.time_min;
      hp = NaN;
      eta = p.eta_p_cruise;
  case 'loiter',v=s.ktas;duration=s.time_min;hp=NaN;eta=p.eta_p_loiter;
  case {'descent','approach'}
   h0=0;if k>1,h0=profile.segments(k-1).alt_ft;end
   roc=-A.descent_fpm;if kind=="approach",roc=-A.approach_fpm;v=A.approach_ktas;cfg='landing_flaps_gear_up';end
   duration=(h-h0)/roc;hp=NaN;
  otherwise,error('C3:Segment','Unsupported mission phase %s.',kind);
 end
 assert(duration>=0 && isfinite(duration),'C3:Duration','Invalid phase duration.');
 n=max(1,ceil(duration/A.step_min));
 for j=1:n
  dt=duration/n/60;alt=h;
  if any(kind==["climb","balked_landing","descent","approach"]),alt=h0+(h-h0)*(j-.5)/n;end
  state=get_state(alt);CL=NaN;required=hp;
  if isnan(required)
   V=v*6076.11549/3600;q=.5*state.rho*V^2;CL=W/(q*obj.geom.S_ref);
   con=struct('config',cfg,'propeller_stopped',false);
   polar=obj.aero.get_config_polar(state,con);
   polar.CD0 = polar.CD0 + options.FailedPropellerDragCD0;
   required=max(0,(q*obj.geom.S_ref*(polar.CD0+polar.K1*CL^2)*V+W*roc/60)/(550*eta));
   if CL>obj.aero.get_CLmax(state,con),reasons(end+1)=kind+": stall";end %#ok<AGROW>
  end
  % Select the motor rating appropriate to this phase.
  % Takeoff and balked landing may use peak power; other phases use continuous
  % power. motor_rating_hp() applies a component-specific continuous limit
  % when supplied, otherwise it retains the configured continuous fraction.
  peakPhase = any(kind == ["takeoff","balked_landing"]);
  rating = p.motor_rating_hp(peakPhase) * motorFraction;

  % Reduce aggregate available shaft power for unavailable motors.
  % This assumes identical motors and does not model asymmetric thrust,
  % aircraft controllability, or redistribution limits between motors.
  % Flag excess demand rather than clipping it: clipping would hide that
  % the aircraft cannot achieve the prescribed speed/climb trajectory.
  if required > rating + 1e-7
      reasons(end+1) = kind + ": motor rating";
  end

  % Preliminary peak-duration screen.
  % If peak power is needed, compare the entire phase duration against the
  % configured peak-time allowance. This is conservative for variable-power
  % phases
  if peakPhase && required > p.motor_rating_hp(false)*motorFraction && duration > p.motor_peak_duration_min
    reasons(end+1) = kind + ": motor peak-duration limit";
  end

  % Convert required propeller-shaft power to DC-bus demand, accounting for
  % motor/inverter losses, then add aircraft accessory demand.
  demand = p.motor_bus_kw(required) + A.accessory_kw;

  % Electric-only phases retain zero generator operation.
  % In other phases, available generator output accounts for altitude and
  % the number of unavailable generator sets.
  available = 0;
  if ~electric
      available = p.generator_available_bus_kw(alt, options.FailedGenerators);
  end

  % Supply propulsion/accessory demand from generators first.
  % The battery supplies any deficit. Surplus generation is optional:
  % available power is capacity, not power that must always be produced.
  discharge = max(0, demand-available);
  charge = 0;
  gen = min(available, demand);

  % Charge only from generator capacity remaining after aircraft demand.
  % Limit charging by:
  %   1. available generator surplus,
  %   2. the configured battery charging-power limit,
  %   3. energy needed to reach the selected SOC target during this timestep.
  % energy is retained battery capacity in kWh; dt is hours.
  % Charging efficiency converts DC-bus charging energy to stored energy.
  if ~electric && available > demand && dt > 0
    charge = min([available-demand,p.battery_max_charge_bus_kw, max(0,chargeTarget-soc)*energy/(p.eta_battery_charge*dt)]);

    % Include charging output in generator dispatch so its fuel consumption
    % is counted by the subsequent generator fuel-flow calculation.
    gen = gen + charge;
  end
  busLimit = p.battery_discharge_bus_limit_kw();
  % Above keeps the mission and performance screens consistent
  if discharge>busLimit+1e-7,reasons(end+1)=kind+": battery power";end %#ok<AGROW>
  if gen>0 && soc<=p.battery_min_soc+1e-10 && discharge>0
   reasons(end+1)=kind+": generator sustained-power shortfall"; %#ok<AGROW>
  end
  before=soc;soc=soc+(charge*p.eta_battery_charge-discharge/p.eta_battery_discharge)*dt/energy;
  if soc<p.battery_min_soc-1e-8,reasons(end+1)=kind+": battery SOC floor";end %#ok<AGROW>
  used=p.generator_fuel_lb_per_hr(gen,alt,operatingGenerators)*dt;
  W=W-used;fuel(k)=fuel(k)+used;elapsed=elapsed+dt*60;
  peakDischarge=max(peakDischarge,discharge);peakCharge=max(peakCharge,charge);
  row=struct('phase',kind,'time_min',elapsed,'duration_min',dt*60,'alt_ft',alt, ...
   'shaft_hp',required,'generator_bus_kw',gen,'battery_discharge_kw',discharge,'battery_charge_kw',charge, ...
   'soc_start',before,'soc_end',soc,'fuel_lb',used,'weight_lb',W,'electric_only',electric,'CL',CL);
  if isempty(rows),rows=row;else,rows(end+1)=row;end %#ok<AGROW>
 end
 weights(end+1)=W; %#ok<AGROW>
end
r=struct('feasible',isempty(reasons),'reasons',unique(reasons),'fuel_lb',sum(fuel), ...
 'fuel_by_phase_lb',fuel,'segment_weight_lb',weights,'initial_SOC',rows(1).soc_start, ...
 'final_SOC',soc,'minimum_SOC',min([rows.soc_end]),'peak_discharge_kw',peakDischarge, ...
 'peak_charge_kw',peakCharge,'elapsed_min',elapsed,'trace',rows,'validated_water_performance',false);

% Keep SOC failures visible; do not clamp SOC to hide energy shortfalls.
r.minimum_SOC = min([r.initial_SOC, [rows.soc_end]]);

dt_hr = [rows.duration_min] / 60;
r.battery_discharge_bus_kWh = sum([rows.battery_discharge_kw] .* dt_hr);

r.battery_stored_discharge_kWh = r.battery_discharge_bus_kWh / p.eta_battery_discharge;

r.battery_charge_bus_kWh = sum([rows.battery_charge_kw] .* dt_hr);

r.assumptions = struct('failed_generators', options.FailedGenerators, ...
    'failed_motors', options.FailedMotors, ...
    'failed_propeller_drag_CD0', options.FailedPropellerDragCD0, ...
    'charge_target_SOC', chargeTarget, ...
    'headwind_kt', options.HeadwindKTAS, ...
    'engine_power_map_used', ~isempty(p.generator_power_map), ...
    'engine_fuel_map_used', ~isempty(p.generator_fuel_map), ...
    'thermal_model_validated', false);
assert(abs(W_TO-W-sum(fuel))<1e-6,'C3:Ledger','Fuel ledger does not balance.');
if options.CheckLimits && ~r.feasible,error('C3:MissionInfeasible','%s',strjoin(r.reasons,'; '));end
end
