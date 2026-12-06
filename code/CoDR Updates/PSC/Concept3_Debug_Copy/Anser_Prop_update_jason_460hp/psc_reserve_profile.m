function profile = psc_reserve_profile(profile, alternate_nm, reserve_ktas)
% Preliminary route-specific alternate screen.
% alternate_nm must come from the intended route/alternate assessment.
% This retains the existing missed approach, reserve climb and final descent.
% It does not derive instrument procedures, routing, or alternate suitability.

arguments
    profile (1,1) struct
    alternate_nm (1,1) double {mustBeFinite,mustBePositive}
    reserve_ktas (1,1) double {mustBeFinite,mustBePositive}
end

segments = profile.segments;
types = string({segments.type});

assert(~any(types=="alternate_cruise" | types=="reserve_cruise"),'PSC:ReserveAlreadyConverted','Apply reserve conversion only once.');

idx = find(types=="loiter");
assert(isscalar(idx), 'PSC:ReserveSegment','Expected exactly one existing loiter reserve.');

reserve = segments(idx);
reserve.type = 'reserve_cruise';
reserve.name = '45-minute reserve at normal cruise speed';
reserve.ktas = reserve_ktas;
reserve.time_min = 45;

% Copy the same field layout, then clear values irrelevant to the alternate.
alternate = reserve;
fields = fieldnames(alternate);
for k = 1:numel(fields)
    alternate.(fields{k}) = [];
end

alternate.type = 'alternate_cruise';
alternate.name = 'Route-specific alternate cruise';
alternate.alt_ft = reserve.alt_ft;
alternate.ktas = reserve_ktas;
alternate.distance_nm = alternate_nm;

profile.segments = [segments(1:idx-1), alternate, reserve, segments(idx+1:end)];

profile.reserve_screen = struct('alternate_nm',alternate_nm, ...
    'reserve_ktas',reserve_ktas, ...
    'reserve_min',45, ...
    'operational_approval_established',false);
end