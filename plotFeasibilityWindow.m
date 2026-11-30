function plotFeasibilityWindow(ax,d)
% Number line in highest-mode frequency: soft limit (travel / clearance /
% stability) to isolation ceiling, with the chosen design marked.
cla(ax); hold(ax,'on'); box(ax,'on');
chosen = max(arrayfun(@(c) max(c.modeHz),d.cases));
fc = min(d.spec.axisCeiling);
fd = d.spec.margin*fc;
w = d.window;
top = 1.25*max([fc chosen]);
plot(ax,[0 top],[0 0],'-','Color',get(ax,'XColor'),'LineWidth',1);
if ~isempty(w) && ~w.empty
    patch(ax,[w.topModeHz(1) w.topModeHz(2) w.topModeHz(2) w.topModeHz(1)],[-0.3 -0.3 0.3 0.3], ...
        [0.2 0.62 0.35],'FaceAlpha',0.35,'EdgeColor','none');
    text(ax,mean(w.topModeHz),0.42,'feasible','HorizontalAlignment','center');
    xline(ax,w.topModeHz(1),'-','f_{n,min}','Color',[0.2 0.45 0.25],'LabelVerticalAlignment','bottom');
    status = sprintf('window %.2f - %.2f Hz',w.topModeHz);
elseif ~isempty(w)
    text(ax,top/2,0.42,'EMPTY WINDOW','HorizontalAlignment','center','Color',[0.82 0.2 0.2],'FontWeight','bold');
    status = 'no stiffness passes every gate';
elseif d.inputs.solveStiffness
    status = 'not computed (findWindow off)';
else
    status = 'forward analysis';
end
xline(ax,fc,'-','ceiling','Color',[0.82 0.2 0.2],'LabelVerticalAlignment','bottom');
xline(ax,fd,'--','design','Color',[0.82 0.2 0.2],'LabelVerticalAlignment','bottom');
plot(ax,chosen,0,'d','Color',get(ax,'XColor'),'MarkerFaceColor',[0.95 0.75 0.2],'MarkerSize',11);
text(ax,chosen,-0.45,sprintf('chosen %.2f Hz',chosen),'HorizontalAlignment','center');
xlim(ax,[0 top]); ylim(ax,[-0.8 0.8]); yticks(ax,[]);
xlabel(ax,'Highest modal frequency (Hz)');
title(ax,sprintf('Feasibility window: %s',status));
hold(ax,'off');
end
