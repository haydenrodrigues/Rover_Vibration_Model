function models = roverCadModels()
% Geometry exports shared by the vibration engine, Isolator Designer and Branchboard.
root = fileparts(mfilename('fullpath'));
models = jsondecode(fileread(fullfile(root,'cad-models.json')));
for i = 1:numel(models)
    models(i).path = fullfile(root,models(i).path);
    path = models(i).path;
    if endsWith(path,'.mat')
        models(i).available = isfile(path);
        continue
    end
    metaFile = fullfile(path,'geometry.json');
    models(i).available = false;
    if isfile(metaFile)
        meta = jsondecode(fileread(metaFile));
        models(i).available = isfile(fullfile(path,meta.meshes.moving)) && ...
            isfile(fullfile(path,meta.meshes.fixed));
    end
end
end
