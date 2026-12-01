function cad = loadCadGeometry(source,includeAttached)
% Geometry for computeDesign, from the live Fusion link or a .mat snapshot.
%   cad = loadCadGeometry(folder)   folder holding geometry.json written by the
%                                   RoverVibrationLink Fusion add-in (cad_live/)
%   cad = loadCadGeometry(file.mat) frozen snapshot (Rover_STEP_geometry.mat)
%   includeAttached (default true): keep assemblies rigidly joined to the box in
%   Fusion (e.g. the 7B thermal package). false gives the bare 7A enclosure.
%
% Both sources return the fields the engine uses: bodyPin, basePin, sensor,
% partVolume, partCG, unitDensityInertia, partBox, referenceGap, isGasket,
% partGroup, partID, shellVertices/Faces, baseVertices/Faces. The live link
% adds partName, partKind, partDensityCAD, useCadDensity and a source record.
% Everything is in the simulation frame (x fore-aft, z up), metres.
if nargin < 2, includeAttached = true; end
source = char(source);
if isfolder(source)
    cad = fromFusion(source,includeAttached);
    return
end
cad = load(source);
n = numel(cad.partVolume);
cad.partName = cad.partGroup;
cad.partKind = repmat({'box'},n,1);
cad.partDensityCAD = nan(n,1);
cad.useCadDensity = false(n,1);
cad.source = struct('type','snapshot','file',source,'document','', ...
    'version',[],'exportedAt','','referencesOutOfDate',false,'isModified',false, ...
    'sensorSource','snapshot','attachedAssemblies',{{}},'skippedRigidLinks',{{}});
cad.meshTolerance = 0;
end

function cad = fromFusion(folder,includeAttached)
metaFile = fullfile(folder,'geometry.json');
assert(isfile(metaFile), ['No Fusion export in %s. Start the RoverVibrationLink add-in in Fusion ' ...
    '(Utilities > Add-Ins) and save the assembly, or set in.geometryFile to a .mat snapshot.'],folder);
meta = jsondecode(fileread(metaFile));
assert(meta.schema == 1,'Unsupported geometry.json schema %d.',meta.schema);
P = meta.parts;
if ~includeAttached
    P = P(strcmp({P.kind},'box'));
end
n = numel(P);
cad.sourceSHA256 = '';
cad.bodyPin = meta.bodyPin;
cad.basePin = meta.basePin;
cad.mountNames = toCellstr(meta.mountNames);
cad.sensor = meta.sensor(:);
cad.partVolume = [P.volume].';
cad.partCG = reshape([P.cg],3,n).';
cad.unitDensityInertia = reshape([P.unitDensityInertia],3,3,n);
cad.isGasket = logical([P.isGasket].');
cad.partGroup = {P.group}.';
cad.partName = {P.name}.';
cad.partKind = {P.kind}.';
cad.partID = (1:n).';
cad.partDensityCAD = [P.cadDensity].';
cad.useCadDensity = strcmp(cad.partKind,'attached');
cad.referenceGap = [P.referenceGap].';
cad.nearestFixed = {P.nearestFixed}.';
% Each part's box is 8 corners x [x y z]; [P.box] is 8 x 3n, so this keeps the
% columns of each part together (a 3x8 reshape mixes x, y and z of different corners).
cad.partBox = reshape([P.box],8,3,n);
cad.meshTolerance = 0;                       % m, chord error of each exported mesh
if isfield(meta.meshes,'surfaceTolerance'), cad.meshTolerance = meta.meshes.surfaceTolerance; end
[cad.shellVertices,cad.shellFaces] = readMesh(fullfile(folder,meta.meshes.moving));
[cad.baseVertices,cad.baseFaces] = readMesh(fullfile(folder,meta.meshes.fixed));
if ~includeAttached
    keep = vertexRangeOfBox(meta);
    [cad.shellVertices,cad.shellFaces] = subsetMesh(cad.shellVertices,cad.shellFaces,keep);
end
s = meta.source;
cad.source = struct('type','fusion','file',metaFile,'document',s.document, ...
    'version',s.version,'exportedAt',s.exportedAt,'referencesOutOfDate',s.referencesOutOfDate, ...
    'isModified',s.isModified,'sensorSource',meta.sensorSource, ...
    'attachedAssemblies',{toCellstr(meta.attachedAssemblies)}, ...
    'skippedRigidLinks',{toCellstr(getOr(meta,'skippedRigidLinks',{}))});
if includeAttached == false, cad.source.attachedAssemblies = {}; end
assert(size(cad.bodyPin,1) == 4 && size(cad.basePin,1) == 4, ...
    'The engine models four mounts; the CAD has %d Pin_Upper/Pin_Lower pairs.',size(cad.bodyPin,1));
if s.referencesOutOfDate
    warning('loadCadGeometry:stale', ['"%s" has out-of-date external references, so the export may ' ...
        'not show the latest saved sub-assembly. Refresh references in Fusion and save.'],s.document);
end
end

function [V,F] = readMesh(file)
fid = fopen(file,'r','ieee-le');
assert(fid > 0,'Cannot open %s.',file);
closer = onCleanup(@() fclose(fid));
counts = fread(fid,2,'uint32=>double');
V = double(reshape(fread(fid,3*counts(1),'single=>single'),3,[]).');
F = reshape(fread(fid,3*counts(2),'int32=>int32'),3,[]).' + 1;
end

function keep = vertexRangeOfBox(meta)
% The exporter meshes the 7A box bodies first, so they are a leading block.
keep = meta.meshes.movingBoxVertices;
end

function [V,F] = subsetMesh(V,F,nKeep)
if ~isfinite(nKeep), return, end
F = F(all(F <= nKeep,2),:);
V = V(1:nKeep,:);
end

function c = toCellstr(x)
% jsondecode gives [] for an empty JSON list, a char for one string and a cell for several.
if isempty(x), c = {}; else, c = cellstr(string(x)); c = c(:).'; end
end

function v = getOr(s,f,d)
v = d;
if isfield(s,f), v = s.(f); end
end
