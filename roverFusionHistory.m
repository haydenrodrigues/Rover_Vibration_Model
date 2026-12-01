function rows = roverFusionHistory()
% Read the same branch ancestry and saved Fusion versions as Branchboard.
folder = fullfile(fileparts(mfilename('fullpath')),'project-tree');
graph = readJson(fullfile(folder,'fusion-graph.json'));
links = readJson(fullfile(folder,'fusion-links.local.json'));
history = readJson(fullfile(folder,'fusion-history.local.json'));
rows = struct('branch',{},'label',{},'parent',{},'parentVersion',{},'link',{},'versions',{});
for key = string(fieldnames(history))'
    record = history.(key);
    if isfield(record,'branch') && ~any(strcmp({graph.branch},record.branch)) && isfield(links,key)
        graph(end+1) = struct('branch',record.branch,'label',links.(key).name, ...
            'parent','','parentVersion',0);
    end
end
for row = reshape(graph,1,[])
    key = matlab.lang.makeValidName(row.branch);
    if ~isfield(links,key) || ~isfield(history,key), continue, end
    link = links.(key);
    record = history.(key);
    if ~strcmp(link.id,record.id) || isempty(record.versions), continue, end
    row.link = link;
    [~,order] = sort([record.versions.number]);
    row.versions = record.versions(order);
    rows(end+1) = row;
end
end

function data = readJson(file)
data = struct();
if isfile(file), data = jsondecode(fileread(file)); end
end
