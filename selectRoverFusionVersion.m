function selection = selectRoverFusionVersion(owner,current)
% Pick a saved CAD revision from the Branchboard graph for the next design run.
selection = [];
rows = roverFusionHistory();
if isempty(rows)
    uialert(owner,'Open CAD history in Branchboard and click Refresh from Fusion first.', ...
        'Fusion history is empty');
    return
end
origin = owner.Position;
fig = uifigure('Name','Fusion CAD history','WindowStyle','modal','Visible','off', ...
    'Position',[origin(1)+35 origin(2)+65 min(960,max(620,origin(3)-70)) 460]);
cleanup = onCleanup(@() delete(fig));
fig.CloseRequestFcn = @(~,~) uiresume(fig);
layout = uigridlayout(fig,[5 3],'RowHeight',{30,'1x',30,50,30}, ...
    'ColumnWidth',{'1x',90,155});
heading = uilabel(layout,'Text','Saved Fusion versions','FontSize',17,'FontWeight','bold');
heading.Layout.Column = [1 3];
panel = uipanel(layout,'BorderType','none','Scrollable','on');
panel.Layout.Row = 2;
panel.Layout.Column = [1 3];

palette = [0.12 0.58 0.59; 0.20 0.47 0.84; 0.82 0.45 0.15; 0.60 0.39 0.82];
nodes = struct('row',{},'number',{},'description',{},'created',{},'versionId',{},'x',{},'y',{});
offsets = zeros(1,numel(rows));
for i = 1:numel(rows)
    row = rows(i);
    upstream = find(strcmp({rows.branch},row.parent),1);
    if row.parentVersion > 0 && ~isempty(upstream) && upstream < i
        offsets(i) = offsets(upstream) + row.parentVersion;
    end
    for version = reshape(row.versions,1,[])
        versionId = '';
        if isfield(version,'versionId'), versionId = version.versionId; end
        nodes(end+1) = struct('row',i,'number',version.number,'description',version.description, ...
            'created',version.created,'versionId',versionId, ...
            'x',offsets(i)+version.number,'y',numel(rows)+1-i);
    end
end
ax = uiaxes(panel,'Position',[1 1 max(790,130+max([nodes.x])*78) max(265,40+numel(rows)*42)], ...
    'XLim',[-1.15 max([nodes.x])+0.6],'YLim',[0.35 numel(rows)+0.55],'Visible','off');
ax.Toolbar.Visible = 'off';
disableDefaultInteractivity(ax);
hold(ax,'on');
for i = 1:numel(rows)
    row = rows(i);
    lane = nodes([nodes.row] == i);
    color = palette(mod(i-1,size(palette,1))+1,:);
    y = lane(1).y;
    text(ax,-1.07,y,row.label,'FontWeight','bold','Interpreter','none','HitTest','off');
    plot(ax,[lane.x],[lane.y],'-','Color',color,'LineWidth',1.6,'HitTest','off');
    upstream = find(strcmp({rows.branch},row.parent),1);
    if isempty(upstream), continue, end
    source = nodes([nodes.row] == upstream & [nodes.number] == row.parentVersion);
    if isscalar(source)
        plot(ax,[source.x lane(1).x],[source.y y],'-','Color',color,'LineWidth',1.5,'HitTest','off');
    else
        originY = numel(rows)+1-upstream;
        plot(ax,[0.02 0.26 0.26 0.02],[originY originY y y],':', ...
            'Color',color,'LineWidth',1.2,'HitTest','off');
    end
end
for i = 1:numel(nodes)
    node = nodes(i);
    color = palette(mod(node.row-1,size(palette,1))+1,:);
    scatter(ax,node.x,node.y,115,color,'filled','ButtonDownFcn',@(~,~) pick(i));
    text(ax,node.x,node.y-0.24,sprintf('v%d',node.number),'HorizontalAlignment','center', ...
        'HitTest','off','FontSize',11);
end
outline = [0.06 0.16 0.29];
if mean(fig.Color) < 0.5, outline = [0.78 0.88 0.99]; end
marker = scatter(ax,NaN,NaN,230,'o','MarkerEdgeColor',outline, ...
    'LineWidth',1.6,'HitTest','off','PickableParts','none');
labels = arrayfun(@(n) sprintf('%s · v%d',rows(n.row).label,n.number),nodes,'UniformOutput',false);
menu = uidropdown(layout,'Items',labels,'ItemsData',1:numel(nodes), ...
    'ValueChangedFcn',@(src,~) pick(src.Value));
menu.Layout.Row = 3;
menu.Layout.Column = [1 3];
detail = uilabel(layout,'WordWrap','on','VerticalAlignment','top');
detail.Layout.Row = 4;
detail.Layout.Column = [1 3];
cancel = uibutton(layout,'Text','Cancel','ButtonPushedFcn',@(~,~) uiresume(fig));
cancel.Layout.Row = 5;
cancel.Layout.Column = 2;
use = uibutton(layout,'Text','Use this version','ButtonPushedFcn',@(~,~) accept());
use.Layout.Row = 5;
use.Layout.Column = 3;
index = numel(rows(1).versions);
if isstruct(current) && ~isempty(current)
    chosen = find(strcmp({rows.branch},current.branch),1);
    if ~isempty(chosen)
        existing = find([nodes.row] == chosen & [nodes.number] == current.number,1);
        if ~isempty(existing), index = existing; end
    end
end
pick(index);
fig.Visible = 'on';
uiwait(fig);

    function target = selectedVersion(i)
        item = nodes(i);
        row = rows(item.row);
        target = struct('branch',row.branch,'number',item.number,'lineage',row.link.id, ...
            'versionId',item.versionId,'label',labels{i});
    end

    function pick(i)
        menu.Value = i;
        marker.XData = nodes(i).x;
        marker.YData = nodes(i).y;
        [~,version] = roverFusionVersion(selectedVersion(i),[],true);
        origin = version.source;
        if isempty(origin), origin = 'First run needs Fusion for direct extraction.'; end
        stamp = string(datetime(nodes(i).created,'ConvertFrom','posixtime', ...
            'TimeZone','Europe/London','Format','dd MMM yyyy HH:mm'));
        detail.Text = sprintf('%s · %s\n%s',stamp,nodes(i).description,origin);
    end

    function accept()
        selection = selectedVersion(menu.Value);
        uiresume(fig);
    end
end
