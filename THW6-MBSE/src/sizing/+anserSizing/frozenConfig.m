function configFile = frozenConfig()
%FROZENCONFIG Path to the CoDR model input shared by sizing and verification.
    sizingFolder = fileparts(fileparts(mfilename('fullpath')));
    repoRoot = fileparts(fileparts(fileparts(sizingFolder)));
    configFile = fullfile(repoRoot, 'code', 'CoDR Updates', 'PSC', ...
        'Concept3_Debug_Copy', '1_Anser_Frozen_Model', ...
        'Anser_380ft2_60ft_Wing_Study', 'anser.json');
end
