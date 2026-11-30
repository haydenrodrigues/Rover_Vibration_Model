function plotDesignSpace(ax,d)
% Damping ratio vs axial stiffness. Upper curve: stiffest isolating axialK
% for each zeta. Lower curve: soft end set by travel/clearance (where a window
% exists). Right axis: worst travel/clearance margin at the upper curve.
cla(ax); yyaxis(ax,'left'); cla(ax); hold(ax,'on'); grid(ax,'on'); box(ax,'on');
ds = d.dampingSearch;
if isempty(ds)
    text(ax,0.5,0.5,'Damping given (solveDamping = false)','Units','normalized', ...
        'HorizontalAlignment','center');
    title(ax,'Damping design space'); hold(ax,'off'); return
end
z = ds.zetaGrid;
red = [0.82 0.2 0.2]; green = [0.2 0.62 0.35];
open = isfinite(ds.axialKMin);
if any(open)
    zo = z(open);
    patch(ax,[zo fliplr(zo)],[ds.axialKMax(open) fliplr(ds.axialKMin(open))],green, ...
        'FaceAlpha',0.3,'EdgeColor','none','DisplayName','feasible');
    plot(ax,zo,ds.axialKMin(open),'-o','Color',green,'DisplayName','k_{min} (travel/clearance)');
end
plot(ax,z,ds.axialKMax,'-o','Color',red,'DisplayName','k_{max} (isolation)');
plot(ax,z(~ds.gatesPass),ds.axialKMax(~ds.gatesPass),'x','Color',red,'MarkerSize',9, ...
    'LineWidth',1.5,'DisplayName','gates fail at k_{max}');
plot(ax,d.damping.zeta,d.stiffness.axialK(1),'p','MarkerSize',15,'Color',get(ax,'XColor'), ...
    'MarkerFaceColor',[0.95 0.75 0.2],'DisplayName','chosen');
ylabel(ax,'axialK per mount (N/m)');
yyaxis(ax,'right'); cla(ax);
plot(ax,z,1000*ds.margin,'--s','DisplayName','worst gate margin');
yline(ax,0,':','HandleVisibility','off');
ylabel(ax,'travel/clearance margin (mm)');
xlabel(ax,'Damping ratio \zeta');
title(ax,sprintf('Damping: chosen \\zeta = %.2f',d.damping.zeta));
subtitle(ax,ds.rule,'FontSize',8);
legend(ax,'Location','best','FontSize',7);
hold(ax,'off');
end
