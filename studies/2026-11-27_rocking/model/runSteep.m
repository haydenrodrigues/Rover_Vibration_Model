function runSteep(angleDeg, ratio)
% Steep-mount check (crossbar protrusion limit): per-mode breakdown at constant vertical stiffness.
% Clearance uses the 'screen' method: the fixed bracket meshes are not moved with the pins, so the
% mesh gap is not meaningful here (and the mesh check crashes at large motions).
S = fileparts(mfilename('fullpath')); root = fileparts(S);
kz = 1487.7*(cosd(35)^2 + 1.2012*sind(35)^2);
ka = kz/(cosd(angleDeg)^2 + ratio*sind(angleDeg)^2);
in = defaultInputs;
in.isolationCriterion = 'transmissibility'; in.clearanceMethod = 'screen';
in.solveStiffness = false; in.solveDamping = false; in.findWindow = false;
in.mounts.axialK = ka; in.mounts.shearK = ratio*ka; in.damping.zeta = 0.08;
in.geometryFile = fullfile(root, sprintf('cad_ang%02d', angleDeg));
d = computeDesign(in);
f = [10 14 25]; lab = {'x','y','z','roll','pitch','yaw'};
fprintf('STEEP ang %d ratio %.1f ka %.0f N/m\n', angleDeg, ratio, ka);
for j = 1:numel(d.cases)
    c = d.cases(j);
    fprintf('STEEP %s comp %s mm | rot %.2f | gates %s\n', c.caseName, mat2str(round(1e3*c.staticCompression.',1)), ...
        c.maxRelRotationDeg, mat2str(cell2mat(struct2cell(c.gates)).'));
    E = c.modalEnergy;
    for m = 1:6
        [s,o] = sort(E(:,m),'descend'); k = o(s > 0.15);
        desc = strjoin(arrayfun(@(i) sprintf('%s %.0f%%', lab{i}, 100*E(i,m)), k, 'uni', 0), ', ');
        fprintf('STEEP   mode %d %6.2f Hz  %s\n', m, c.modeHz(m), desc);
    end
    Tr = zeros(3,3);
    for q = 1:3
        w = 2*pi*f(q); H = (c.K - w^2*c.M + 1i*w*c.C)\(c.Kb + 1i*w*c.Cb);
        Tr(:,q) = abs([H(4,4); H(5,5); H(6,6)]);
    end
    fprintf('STEEP   T 10/14/25 Hz: x %s y %s z %s | roll %s pitch %s yaw %s\n', mat2str(round(c.Taxis(:,1).',2)), ...
        mat2str(round(c.Taxis(:,2).',2)), mat2str(round(c.Taxis(:,3).',2)), mat2str(round(Tr(1,:),2)), ...
        mat2str(round(Tr(2,:),2)), mat2str(round(Tr(3,:),2)));
end
end
