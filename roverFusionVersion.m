function [folder,version] = roverFusionVersion(selection,progress,cacheOnly)
% Resolve an exact saved Fusion version to local MATLAB geometry.
% On a cache miss, request direct extraction by BranchboardFusion.
if nargin < 2, progress = []; end
if nargin < 3, cacheOnly = false; end
assert(isstruct(selection) && isscalar(selection) && all(isfield(selection,{'branch','number'})), ...
    'Set fusionVersion with a Branchboard branch and a saved version number.');
rows = roverFusionHistory();
row = rows(strcmp({rows.branch},selection.branch));
assert(isscalar(row),'Fusion history for branch "%s" is unavailable. Refresh it from Branchboard.',selection.branch);
saved = row.versions([row.versions.number] == selection.number);
assert(isscalar(saved),'Branch "%s" has no recorded saved version v%d.',row.label,selection.number);
lineage = row.link.id;
suffix = regexp(lineage,'^urn:adsk\.wipprod:dm\.lineage:([A-Za-z0-9_-]+)$','tokens','once');
assert(~isempty(suffix),'The Fusion link for this branch has an invalid lineage ID.');
expected = '';
if isfield(saved,'versionId'), expected = saved.versionId; end
if isfield(selection,'lineage')
    assert(strcmp(selection.lineage,lineage),'The Fusion link changed. Select the version again.');
end
if isfield(selection,'versionId') && ~isempty(selection.versionId)
    assert(isempty(expected) || strcmp(selection.versionId,expected), ...
        'The Fusion version ID changed. Select the version again.');
    expected = selection.versionId;
end
version = struct('branch',row.branch,'document',row.link.name,'number',saved.number, ...
    'lineage',lineage,'versionId',expected,'source','');
root = fullfile(fileparts(mfilename('fullpath')),'project-tree');
exchange = fullfile(root,'fusion-analysis.local');
cache = fullfile(exchange,suffix{1},sprintf('v%d',saved.number));
folder = exactCache();
if ~isempty(folder)
    version.source = 'Fusion cache';
    return
end

% These older exports were pinned to the branch identity in the local setup.
% Draft exports and the live folder can have different geometry from the saved version.
if isfield(row.link,'verifiedAnalysisExports')
    verified = row.link.verifiedAnalysisExports;
    if strcmp(verified.lineage,lineage)
        models = roverCadModels();
        match = [models.available] & ~[models.draft] & [models.version] == saved.number & ...
            strcmp({models.branch},row.branch) & ismember({models.id},verified.catalogIds);
        model = models(match);
        if isscalar(model)
            exported = readGeometry(model.path);
            if ~isempty(exported) && isequal(exported.version,saved.number) && ~exported.referencesOutOfDate
                folder = model.path;
                version.source = 'verified local export';
                return
            end
        end
    end
end
if cacheOnly, return, end

heartbeat = dir(fullfile(root,'fusion-analysis-ready.local'));
assert(~isempty(heartbeat) && abs(now-heartbeat.datenum)*86400 < 10, ...
    'This version needs its first extraction. Start Fusion with the current BranchboardFusion add-in and try again.');
jobs = fullfile(exchange,'jobs');
[ok,message] = mkdir(jobs);
assert(ok,'%s',message);
base = tempname(jobs);
request = [base '.request.json'];
reply = [base '.result.json'];
pending = [base '.tmp'];
cleanup = onCleanup(@() removeJob({request,reply,pending}));
args = struct('branch',row.branch,'id',lineage,'version',saved.number,'versionId',expected, ...
    'created',posixtime(datetime('now','TimeZone','UTC')));
file = fopen(pending,'w','n','UTF-8');
assert(file >= 0,'Cannot write the Fusion analysis request.');
fprintf(file,'%s',jsonencode(args));
fclose(file);
[ok,message] = movefile(pending,request);
assert(ok,'%s',message);

if ~isempty(progress), progress(sprintf('Extracting %s v%d in Fusion',row.label,saved.number)); end
started = tic;
while toc(started) < 240
    if isfile(reply)
        response = jsondecode(fileread(reply));
        if ~response.ok, error('roverFusionVersion:ExtractionFailed','%s',response.message); end
        folder = exactCache();
        assert(~isempty(folder),'Fusion returned without a complete export for the requested version.');
        version.source = 'Fusion cache';
        return
    end
    pause(0.4)
end
error('roverFusionVersion:Timeout','Fusion did not finish extracting %s v%d within four minutes.',row.label,saved.number);

    function path = exactCache()
        path = '';
        meta = readGeometry(cache);
        if ~isempty(meta) && isequal(meta.version,saved.number) && isfield(meta,'lineage') && ...
                strcmp(meta.lineage,lineage) && isfield(meta,'versionId') && ~isempty(meta.versionId) && ...
                (isempty(expected) || strcmp(meta.versionId,expected))
            path = cache;
            version.versionId = meta.versionId;
        end
    end
end

function source = readGeometry(folder)
source = [];
file = fullfile(folder,'geometry.json');
if ~isfile(file), return, end
try
    data = jsondecode(fileread(file));
    if data.schema == 1 && ~data.source.isModified && ...
            isfile(fullfile(folder,data.meshes.fixed)) && isfile(fullfile(folder,data.meshes.moving))
        source = data.source;
    end
catch
    % An incomplete or corrupt cache is a miss.
end
end

function removeJob(files)
for file = files
    if isfile(file{1}), delete(file{1}); end
end
end
