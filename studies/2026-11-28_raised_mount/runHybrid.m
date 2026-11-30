function runHybrid(clearance)
% Chamfer corner springs kept, plus 4 vertical inboard springs on the crossbars.
% Forward runs on the fork geometry at the fork's solved design
% (axialK 1568.4, shearK 1883.8 N/m, zeta 0.04). Uses the rocking-study engine,
% which accepts in.extraSprings rows [x y z kx ky kz cx cy cz] (sim frame, SI).
% clearance: 'screen' (fast, conservative) or 'mesh'.
if nargin < 1, clearance = 'screen'; end
here = fileparts(mfilename('fullpath'));
model = fullfile(here,'..','2026-11-27_rocking','model');
addpath(model);
c0 = onCleanup(@() rmpath(model));

base = defaultInputs;
base.isolationCriterion = 'transmissibility';
base.solveStiffness = false; base.solveDamping = false; base.findWindow = false;
base.geometryFile = fullfile(here,'cad_fork_iso');
base.damping.zeta = 0.04;
base.clearanceMethod = clearance;
kA = 1568.4; kS = 1883.8; ratio = kS/kA;

cad = loadCadGeometry(base.geometryFile);
zPin = mean(cad.bodyPin(:,3));                      % inboard seats at body-pin height
xi = 0.080; yi = 0.050;                              % crossbar stations, mid-width offsets
P = [ xi  yi; xi -yi; -xi  yi; -xi -yi];

% vertical stiffness of one leaning corner spring (35 deg)
kvCorner = @(a,s) a*cosd(35)^2 + s*sind(35)^2;
Kv = 4*kvCorner(kA,kS);                              % total vertical stiffness to keep

runs = {};
runs(end+1,:) = {'A corners only (fork design)', 1, 0};
runs(end+1,:) = {'B corners + inboard, same rate each', 1, kA};
runs(end+1,:) = {'C corners + soft inboard (1/3 rate)', 1, kA/3};
for f = [0.5 0.3 0.15]                               % corner share of vertical stiffness
    kz = (1-f)*Kv/4;
    runs(end+1,:) = {sprintf('D corners %d%% + inboard %d%% (same total)',round(100*f),round(100*(1-f))), f, kz}; %#ok<AGROW>
end

fr = [10 14 25];
for i = 1:size(runs,1)
    in = base; s = runs{i,2}; kz = runs{i,3};
    in.mounts.axialK = s*kA; in.mounts.shearK = s*kS;
    if kz > 0
        m4 = 3.91/4;
        kh = ratio*kz;                               % coil sideways stiffness, same ratio
        cz = 2*in.damping.zeta*sqrt(kz*m4); ch = 2*in.damping.zeta*sqrt(kh*m4);
        in.extraSprings = [P, repmat(zPin,4,1), repmat([kh kh kz ch ch cz],4,1)];
    end
    t = tic;
    try
        d = computeDesign(in);
    catch err
        fprintf('HYB %-44s ERROR %s\n', runs{i,1}, err.message); continue
    end
    fprintf('HYB %-44s (%.0f s)\n', runs{i,1}, toc(t));
    for j = 1:numel(d.cases)
        c = d.cases(j);
        Tr = zeros(2,3);
        for k = 1:3
            w = 2*pi*fr(k);
            H = (c.K - w^2*c.M + 1i*w*c.C)\(c.Kb + 1i*w*c.Cb);
            Tr(:,k) = abs([H(4,4); H(5,5)]);
        end
        fprintf('HYB   %-5s modes %s | Tpitch %s Troll %s | Tworst %s | rot %.2f | gap %.2f | comp %.2f mm | gates %d\n', ...
            c.caseName, mat2str(round(c.modeHz.',2)), mat2str(round(Tr(2,:),2)), mat2str(round(Tr(1,:),2)), ...
            mat2str(round(c.Tworst,3)), c.maxRelRotationDeg, 1e3*c.sampledGapLowerBound, 1e3*max(c.staticCompression), ...
            all(cell2mat(struct2cell(c.gates))));
    end
end
end
