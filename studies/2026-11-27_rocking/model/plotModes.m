function plotModes(ax,d)
% Six modal frequencies per gravity case against their ceilings
% (green = clears its ceiling, red = above it).
cla(ax); hold(ax,'on'); grid(ax,'on'); box(ax,'on');
n = numel(d.cases);
w = 0.8/n;
for j = 1:n
    c = d.cases(j);
    x = (1:6) + (j-(n+1)/2)*w;
    ok = c.modeHz <= c.modeLimitHz;
    b = bar(ax,x,c.modeHz,w*0.9,'FaceColor','flat','EdgeColor','none');
    b.CData = ok.*[0.2 0.62 0.35] + ~ok.*[0.82 0.2 0.2];
    text(ax,x,c.modeHz,c.caseName(1),'HorizontalAlignment','center', ...
        'VerticalAlignment','bottom','FontSize',8);
    lim = c.modeLimitHz;
    lim(~isfinite(lim)) = NaN;
    plot(ax,x,lim,'_','Color',get(ax,'XColor'),'MarkerSize',14,'LineWidth',1.5);
end
xticks(ax,1:6); xlabel(ax,'Mode'); ylabel(ax,'f_n (Hz)');
title(ax,'Modes vs ceilings (bar = f_n, dash = limit)');
hold(ax,'off');
end
