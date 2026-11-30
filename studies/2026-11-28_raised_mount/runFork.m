function runFork(geo, ratio, solve)
% Vibration check on a Fusion export (main engine, mesh clearance).
% solve = false: forward run at the v8 design (axialK 1487.7, shearK = ratio*axialK, zeta 0.08)
% solve = true : full stiffness + damping solve and feasibility window (as for the v8 check)
here = fileparts(mfilename('fullpath'));
addpath(fullfile(here,'..','..'));                    % main Rover_Vibration_Model engine
in = defaultInputs;
in.isolationCriterion = 'transmissibility';
in.geometryFile = fullfile(here, geo);
if ~solve
    in.solveStiffness = false; in.solveDamping = false; in.findWindow = false;
    in.mounts.axialK = 1487.7; in.mounts.shearK = ratio*1487.7; in.damping.zeta = 0.08;
end
d = computeDesign(in);
f = [10 14 25]; lab = {'x','y','z','roll','pitch','yaw'};
fprintf('FORK %s ratio %.1f solve %d | mass %.3f kg CG %s mm | k axial %.1f shear %.1f zeta %.2f\n', geo, ratio, solve, ...
    d.mass, mat2str(round(1e3*d.referenceCG.',2)), d.stiffness.axialK(1), d.stiffness.shearK(1), d.damping.zeta);
if isfield(d,'window') && isstruct(d.window) && isfield(d.window,'axialK'), fprintf('FORK window axialK %s\n', mat2str(round(d.window.axialK))); end
for j = 1:numel(d.cases)
    c = d.cases(j);
    fprintf('FORK %s comp %s mm (dyn %s) | gap %.2f mm static %.2f | rot %.2f | gates %s\n', c.caseName, ...
        mat2str(round(1e3*c.staticCompression.',2)), mat2str(round(1e3*c.compressionStroke.',2)), ...
        1e3*c.sampledGapLowerBound, 1e3*c.staticGapLowerBound, c.maxRelRotationDeg, mat2str(cell2mat(struct2cell(c.gates)).'));
    E = c.modalEnergy;
    for m = 1:6
        [s,o] = sort(E(:,m),'descend'); k = o(s > 0.15);
        fprintf('FORK   mode %d %6.2f Hz  %s\n', m, c.modeHz(m), strjoin(arrayfun(@(i) sprintf('%s %.0f%%', lab{i}, 100*E(i,m)), k, 'uni', 0), ', '));
    end
    Tr = zeros(3,3);
    for q = 1:3
        w = 2*pi*f(q); H = (c.K - w^2*c.M + 1i*w*c.C)\(c.Kb + 1i*w*c.Cb);
        Tr(:,q) = abs([H(4,4); H(5,5); H(6,6)]);
    end
    fprintf('FORK   T 10/14/25: worst %s | x %s y %s z %s | roll %s pitch %s yaw %s\n', mat2str(round(c.Tworst,3)), ...
        mat2str(round(c.Taxis(:,1).',2)), mat2str(round(c.Taxis(:,2).',2)), mat2str(round(c.Taxis(:,3).',2)), ...
        mat2str(round(Tr(1,:),2)), mat2str(round(Tr(2,:),2)), mat2str(round(Tr(3,:),2)));
end
end
