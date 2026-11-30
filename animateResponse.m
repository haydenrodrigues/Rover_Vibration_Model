function animateResponse(ax,d,caseIndex,keepGoing)
% Play the time-domain response of one gravity case into the given axes.
% keepGoing (optional): handle returning false to stop early (GUI Stop button).
if nargin < 3, caseIndex = 1; end
if nargin < 4, keepGoing = @() true; end
run = d.cases(caseIndex);
mounts = d.mounts;
cad = d.cad;
g = d.referenceCG;
added = d.inputs.addedBodies;
fig = ancestor(ax,'figure');
cla(ax); hold(ax,'on'); grid(ax,'on'); axis(ax,'equal'); view(ax,32,20);
xlabel(ax,'Fore-aft x (m)'); ylabel(ax,'Transverse y (m)'); zlabel(ax,'Up z (m)');
body = hgtransform('Parent',ax); base = hgtransform('Parent',ax);
patch('Parent',base,'Vertices',cad.baseVertices,'Faces',double(cad.baseFaces), ...
    'FaceColor',[.54 .58 .61],'EdgeColor','none');
patch('Parent',body,'Vertices',cad.shellVertices-g.','Faces',double(cad.shellFaces), ...
    'FaceColor',[.12 .55 .62],'EdgeColor','none');
signs = [-1 -1 -1; 1 -1 -1; 1 1 -1; -1 1 -1; -1 -1 1; 1 -1 1; 1 1 1; -1 1 1];
for j = 1:size(added,1)
    patch('Parent',body,'Vertices',signs.*(added(j,5:7)/2) + added(j,2:4)-g.', ...
        'Faces',[1 2 3 4;5 6 7 8;1 2 6 5;2 3 7 6;3 4 8 7;4 1 5 8], ...
        'FaceColor',[.92 .66 .2],'FaceAlpha',.45,'EdgeColor','none');
end
camlight(ax,'headlight'); lighting(ax,'gouraud');
lines = gobjects(4,1);
for j = 1:4, lines(j) = plot3(ax,nan,nan,nan,'r-','LineWidth',2); end
frames = unique(round(linspace(1,numel(run.time),ceil(run.time(end)*30)+1)));
for i = frames
    if ~isgraphics(fig) || ~isgraphics(ax) || ~keepGoing(), return; end
    q = run.pose(i,:).'; b = run.baseMotion(i,:).';
    R = rotationMatrix(q(4:6))*run.rotation; pos = run.cg+q(1:3);
    Rb = rotationMatrix(b(4:6));
    set(body,'Matrix',[R pos;0 0 0 1]); set(base,'Matrix',[Rb b(1:3);0 0 0 1]);
    upper = (R*mounts.topLocal.').'+pos.'; lower = (Rb*mounts.basePins.').'+b(1:3).';
    for j = 1:4
        set(lines(j),'XData',[lower(j,1) upper(j,1)],'YData',[lower(j,2) upper(j,2)], ...
            'ZData',[lower(j,3) upper(j,3)]);
    end
    if i == 1, axis(ax,'padded'); axis(ax,'manual'); end
    title(ax,sprintf('%s | %.2f s | true scale',run.caseName,run.time(i)));
    drawnow; pause(1/30);
end
end

function R = rotationMatrix(theta)
a = norm(theta);
S = [0 -theta(3) theta(2); theta(3) 0 -theta(1); -theta(2) theta(1) 0];
if a < 1e-8
    R = eye(3) + S + S*S/2;
else
    R = eye(3) + sin(a)/a*S + (1-cos(a))/a^2*(S*S);
end
end
