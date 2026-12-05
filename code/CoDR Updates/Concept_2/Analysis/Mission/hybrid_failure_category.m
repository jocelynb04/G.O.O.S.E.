function category=hybrid_failure_category(reason)
%HYBRID_FAILURE_CATEGORY Separate capacity-dependent and hardware failures.
    reason=string(reason);
    if strlength(reason)==0, category="none";
    elseif contains(reason,"SOC does not balance"), category="periodic_convergence";
    elseif contains(reason,"SOC floor"), category="battery_energy";
    elseif contains(reason,"battery discharge") || contains(reason,"battery peak duty"), category="battery_power";
    elseif contains(reason,"stall") || contains(reason,"span"), category="geometry";
    elseif contains(reason,"assist duration"), category="assist_duration";
    else, category="source_power";
    end
end
