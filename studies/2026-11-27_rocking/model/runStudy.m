% Scratch study: chamfered (35 deg) vs vertical mounts, and leaf-spring restraints.
% Forward runs at the solved v8 design (axialK 1487.7, shearK 1787, zeta 0.08).
S = fileparts(mfilename('fullpath'));
root = fileparts(S);
base = defaultInputs;
base.isolationCriterion = 'transmissibility';
base.solveStiffness = false; base.solveDamping = false; base.findWindow = false;
base.mounts.axialK = 1487.7; base.mounts.shearK = 1787.0; base.damping.zeta = 0.08;
base.geometryFile = fullfile(root,'cad_chamfer');

% Spring-steel leaf, t 0.3 x b 10 x L 30 mm cantilever:
kOut = 500;      % N/m, bending through the thickness
kIn  = 5.6e5;    % N/m, bending across the width (in-plane)
sides = [0  0.075 0.060; 0 -0.075 0.060];   % mid-length on each side wall
leaf = @(k) [sides, repmat(k,2,1), zeros(2,3)];

runs = {
 'A chamfer 35deg (current)',            base
 'B vertical mounts, same springs',      setfield(base,'geometryFile',fullfile(root,'cad_vertical'))
 'C chamfer + leaf, plane || side wall', setfield(base,'extraSprings',leaf([kIn kOut kIn]))
 'D chamfer + leaf, plane horizontal',   setfield(base,'extraSprings',leaf([kIn kIn kOut]))
 'E chamfer + ideal lateral-only 2 kN/m',setfield(base,'extraSprings',leaf([0 2000 0]))
};
vs = base; vs.geometryFile = fullfile(root,'cad_vertical');
vs.solveStiffness = true; vs.findWindow = true;
runs(end+1,:) = {'F vertical mounts, stiffness re-solved', vs};

for i = 1:size(runs,1)
    t = tic;
    try
        d = computeDesign(runs{i,2});
    catch err
        fprintf('\n### %s\nERROR %s\n', runs{i,1}, err.message); continue
    end
    fprintf('\n### %s  (%.0f s)\n', runs{i,1}, toc(t));
    fprintf('k axial %.0f shear %.0f N/m\n', d.stiffness.axialK(1), d.stiffness.shearK(1));
    for j = 1:numel(d.cases)
        c = d.cases(j);
        fprintf('%s: modes %s Hz\n', c.caseName, mat2str(round(c.modeHz.',2)));
        fprintf('  Tx Ty Tz at 10/14/25 Hz: %s  worst %s\n', mat2str(round(c.Taxis,3)), mat2str(round(c.Tworst,3)));
        fprintf('  min gap %.2f mm (static %.2f) | static comp %s mm | dyn comp %s | rot %.2f deg\n', ...
            1e3*c.sampledGapLowerBound, 1e3*c.staticGapLowerBound, mat2str(round(1e3*c.staticCompression.',2)), ...
            mat2str(round(1e3*c.compressionStroke.',2)), c.maxRelRotationDeg);
        disp(c.gates)
    end
    if isfield(d,'window') && ~isempty(d.window) && isfield(d.window,'axialK'), fprintf('window axialK %s\n', mat2str(round(d.window.axialK))); end
end
