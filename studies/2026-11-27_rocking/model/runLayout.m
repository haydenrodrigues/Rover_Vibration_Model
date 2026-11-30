function runLayout(geoName, payload, ratio)
% Layout check: mount fore-aft position and 7C payload, constant springs (v8 solved design).
S = fileparts(mfilename('fullpath')); root = fileparts(S);
in = defaultInputs;
in.isolationCriterion = 'transmissibility';
in.solveStiffness = false; in.solveDamping = false; in.findWindow = false;
in.mounts.axialK = 1487.7; in.mounts.shearK = ratio*1487.7; in.damping.zeta = 0.08;
in.geometryFile = fullfile(root, geoName);
if payload   % 2 kg max payload (REQ-PAY-26) on the lid: 250 x 144 x 120 mm block, lid top z = 82.3 mm
    in.addedBodies = [2.0, 0.025, -0.001, 0.0823+0.060, 0.250, 0.144, 0.120];
end
d = computeDesign(in);
f = [10 14 25];
fprintf('RES %-12s payload %d ratio %.1f | mass %.2f kg CGz %.1f mm\n', geoName, payload, ratio, d.mass, 1e3*d.referenceCG(3));
for j = 1:numel(d.cases)
    c = d.cases(j);
    Tr = zeros(2,3);
    for k = 1:3
        w = 2*pi*f(k);
        H = (c.K - w^2*c.M + 1i*w*c.C)\(c.Kb + 1i*w*c.Cb);
        Tr(:,k) = abs([H(4,4); H(5,5)]);
    end
    fprintf('RES   %-5s modes %s | Troll %s Tpitch %s | Tworst %s | rot %.2f | gap %.2f | comp %.2f | gates %d\n', ...
        c.caseName, mat2str(round(c.modeHz.',2)), mat2str(round(Tr(1,:),2)), mat2str(round(Tr(2,:),2)), ...
        mat2str(round(c.Tworst,3)), c.maxRelRotationDeg, 1e3*c.sampledGapLowerBound, 1e3*max(c.staticCompression), ...
        all(cell2mat(struct2cell(c.gates))));
end
end
