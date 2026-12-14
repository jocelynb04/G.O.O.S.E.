function configFile = frozenConfig()
%FROZENCONFIG Path to the CoDR model input shared by sizing and verification.
    sizingFolder = fileparts(fileparts(mfilename('fullpath')));
    repoRoot = fileparts(fileparts(fileparts(sizingFolder)));
    configFile = fullfile(repoRoot, 'models', 'Anser', 'CoDR', 'anser.json');
end
