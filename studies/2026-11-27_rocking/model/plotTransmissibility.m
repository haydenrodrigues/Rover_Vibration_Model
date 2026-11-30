function plotTransmissibility(ax,d)
% Worst-translation transmissibility at the lid sensor vs frequency for each
% gravity case, with each excitation's target and result, the design
% natural-frequency ceiling and the modes.
cla(ax); hold(ax,'on'); grid(ax,'on'); box(ax,'on');
colors = lines(numel(d.cases));
h = gobjects(0); names = {};
for j = 1:numel(d.cases)
    c = d.cases(j);
    h(end+1) = plot(ax,c.freqGrid,c.Tcurve,'-','Color',colors(j,:),'LineWidth',1.6); %#ok<AGROW>
    names{end+1} = sprintf('%s T_{worst}',c.caseName); %#ok<AGROW>
    plot(ax,c.checkHz,c.T,'o','Color',colors(j,:),'MarkerFaceColor',colors(j,:),'HandleVisibility','off');
    for k = 1:6
        xline(ax,c.modeHz(k),':','Color',colors(j,:),'HandleVisibility','off');
    end
end
spec = d.spec;
fg = get(ax,'XColor');
h(end+1) = plot(ax,spec.f,spec.T,'v','Color',fg,'MarkerFaceColor',fg,'MarkerSize',9);
names{end+1} = 'target T';
for i = 1:numel(spec.f)
    plot(ax,spec.f(i)*[0.93 1.07],spec.T(i)*[1 1],'-','Color',fg,'LineWidth',1.5,'HandleVisibility','off');
end
fc = spec.margin*min(spec.axisCeiling);
h(end+1) = xline(ax,fc,'--','Color',[0.75 0.1 0.1],'LineWidth',1.2);
names{end+1} = sprintf('design f_n ceiling %.2f Hz',fc);
yline(ax,1,'-','Color',[0.5 0.5 0.5],'HandleVisibility','off');
set(ax,'YScale','log');
xlim(ax,[d.cases(1).freqGrid(1) d.cases(1).freqGrid(end)]);
xlabel(ax,'Frequency (Hz)'); ylabel(ax,'Acceleration transmissibility (-)');
title(ax,sprintf('Transmissibility | axialK %.0f N/m, shearK %.0f N/m | %s', ...
    d.stiffness.axialK(1),d.stiffness.shearK(1),verdict(d.pass)));
legend(ax,h,names,'Location','northeast');
hold(ax,'off');
end

function s = verdict(ok)
s = 'FAIL';
if ok, s = 'PASS'; end
end
