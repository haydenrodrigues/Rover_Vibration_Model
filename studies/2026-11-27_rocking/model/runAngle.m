function runAngle(angleDeg, ratio)
% Mount-angle sweep at constant vertical stiffness (same bounce mode and sag as the v8 design).
S = fileparts(mfilename('fullpath')); root = fileparts(S);
kz = 1487.7*(cosd(35)^2 + 1.2012*sind(35)^2);          % vertical stiffness of the current design per mount
ka = kz/(cosd(angleDeg)^2 + ratio*sind(angleDeg)^2);
in = defaultInputs;
in.isolationCriterion = 'transmissibility';
in.solveStiffness = false; in.solveDamping = false; in.findWindow = false;
in.mounts.axialK = ka; in.mounts.shearK = ratio*ka; in.damping.zeta = 0.08;
in.geometryFile = fullfile(root, sprintf('cad_ang%02d', angleDeg));
d = computeDesign(in);
f = [10 14 25];
for j = 1:numel(d.cases)
    c = d.cases(j);
    E = c.modalEnergy;                                   % DOF x mode
    rockShare = sum(E(4:5,:),1);                         % roll + pitch share per mode
    [~,ord] = sort(rockShare,'descend'); rm = sort(ord(1:2));
    Tr = zeros(2,3);
    for k = 1:3
        w = 2*pi*f(k);
        H = (c.K - w^2*c.M + 1i*w*c.C)\(c.Kb + 1i*w*c.Cb);
        Tr(:,k) = abs([H(4,4); H(5,5)]);                % roll, pitch rotation transmissibility
    end
    fprintf('RES ang %2d ratio %.1f %-5s ka %6.0f | modes %s | rock modes %s Hz (share %s) | Troll %s Tpitch %s | Tworst %s | rot %.2f deg | gap %.2f | comp %.2f | gates %d\n', ...
        angleDeg, ratio, c.caseName, ka, mat2str(round(c.modeHz.',2)), mat2str(round(c.modeHz(rm).',2)), ...
        mat2str(round(rockShare(rm),2)), mat2str(round(Tr(1,:),3)), mat2str(round(Tr(2,:),3)), ...
        mat2str(round(c.Tworst,3)), c.maxRelRotationDeg, 1e3*c.sampledGapLowerBound, 1e3*max(c.staticCompression), ...
        all(cell2mat(struct2cell(c.gates))));
end
end
