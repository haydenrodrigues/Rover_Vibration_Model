% Chamfer vs vertical when the coil's lateral (shear) stiffness is realistic, i.e. well below axial.
S = fileparts(mfilename('fullpath')); root = fileparts(S);
base = defaultInputs;
base.isolationCriterion = 'transmissibility';
base.solveStiffness = false; base.solveDamping = false; base.findWindow = false;
base.mounts.axialK = 1487.7; base.damping.zeta = 0.08;
geos = {'chamfer 35deg','cad_chamfer'; 'vertical','cad_vertical'};
for ratio = [0.5 0.3 0.1]
  for g = 1:2
    in = base; in.geometryFile = fullfile(root,geos{g,2}); in.mounts.shearK = ratio*1487.7;
    d = computeDesign(in);
    fprintf('\n### shear/axial %.1f, %s\n', ratio, geos{g,1});
    for j = 1:numel(d.cases)
      c = d.cases(j);
      fprintf('%-5s modes %s Hz | worst T 10/14/25 %s | Ty14 %.3f Tx14 %.3f | gap %.2f mm | rot %.2f deg | gates %s\n', c.caseName, ...
        mat2str(round(c.modeHz.',2)), mat2str(round(c.Tworst,3)), c.Taxis(2,2), c.Taxis(2,1), ...
        1e3*c.sampledGapLowerBound, c.maxRelRotationDeg, mat2str(cell2mat(struct2cell(c.gates)).'));
    end
  end
end
