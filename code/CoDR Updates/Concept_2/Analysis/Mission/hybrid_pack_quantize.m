function E=hybrid_pack_quantize(E,quantum)
% Round to full string increments without counting floating-point roundoff
% as a physical requirement for another complete battery increment.
    validateattributes(E,{'numeric'},{'scalar','real','finite','nonnegative'});
    validateattributes(quantum,{'numeric'},{'scalar','real','finite','positive'});
    units=E/quantum; nearest=round(units);
    if abs(units-nearest)<=1e-10*max(1,abs(units)), units=nearest; end
    E=ceil(units)*quantum;
end
