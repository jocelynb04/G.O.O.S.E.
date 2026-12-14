function [root,restorePath,shared]=setup_twin_paths()
% Restore the caller's MATLAB path when the entry point returns.
root=fileparts(fileparts(mfilename('fullpath')));
shared=fullfile(fileparts(root),'Ampaire Hybrid');
sharedSource=fullfile(shared,'src');
assert(isfolder(sharedSource),'TwinHybrid:Dependency', ...
    'Keep Twin-Hybrid beside Ampaire Hybrid.');
originalPath=path;
restorePath=onCleanup(@() path(originalPath));
addpath(genpath(sharedSource),fullfile(root,'src'),'-begin');
end
