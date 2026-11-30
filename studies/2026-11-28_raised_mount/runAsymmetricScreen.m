function runAsymmetricScreen()
% Frequency-only layout comparison. Preserve the fork's +Z chamfered mounts
% and use Option B's inboard mounts at -Z. The geometry of this combination
% has not been built. Do not use the temporary meshes for clearance results.
here = fileparts(mfilename('fullpath'));
addpath(fullfile(here,'..','..'));
originals = {fullfile(here,'cad_fork_iso'), fullfile(here,'cad_optb')};
meta = cellfun(@(p) jsondecode(fileread(fullfile(p,'geometry.json'))), ...
    originals,'UniformOutput',false);
assert(isequal(meta{1}.mountNames,meta{2}.mountNames));
front = startsWith(meta{1}.mountNames,'ISO_ZP');
assert(nnz(front)==2 && numel(front)==4);

scratch = tempname;
mkdir(scratch);
cleanup = onCleanup(@() rmdir(scratch,'s'));
names = {'Fork mass and inertia','Option B mass and inertia'};
in = defaultInputs;
in.isolationCriterion = 'transmissibility';
in.solveDamping = false;
in.findWindow = false;
in.clearanceMethod = 'screen';
in.duration = 0.25;
in.freqGrid = [10 11 12 14];
for i = 1:2
    d = meta{i};
    d.bodyPin(front,:) = meta{1}.bodyPin(front,:);
    d.basePin(front,:) = meta{1}.basePin(front,:);
    d.bodyPin(~front,:) = meta{2}.bodyPin(~front,:);
    d.basePin(~front,:) = meta{2}.basePin(~front,:);
    d.source.document = 'Asymmetric mount position screen';
    folder = fullfile(scratch,sprintf('model%d',i));
    mkdir(folder);
    writelines(jsonencode(d),fullfile(folder,'geometry.json'));
    copyfile(fullfile(originals{i},d.meshes.moving),folder);
    copyfile(fullfile(originals{i},d.meshes.fixed),folder);
    in.geometryFile = folder;
    fprintf('\n%s\n',names{i});
    held = [1568.4 1883.8 0.04; 1572.4 1888.7 0.06].';
    in.solveStiffness = false;
    for setting = held
        in.mounts.axialK = setting(1);
        in.mounts.shearK = setting(2);
        in.damping.zeta = setting(3);
        report(computeDesign(in),'Fixed spring settings');
    end
    in.solveStiffness = true;
    for zeta = [0.04 0.06 0.08]
        in.damping.zeta = zeta;
        report(computeDesign(in),'Retuned for translational isolation');
    end
end
end

function report(d,label)
fprintf('%s, zeta %.2f, kA/kS %.1f / %.1f N/m\n',label,d.damping.zeta, ...
    d.stiffness.axialK(1),d.stiffness.shearK(1));
for c = d.cases
    fprintf('%s modes %s Hz\n',c.caseName,mat2str(round(c.modeHz.',2)));
    fprintf('%g Hz roll %.4f pitch %.4f translation %.4f\n', ...
        [c.freqGrid.'; c.TrotCurve(:,1:2).'; c.Tcurve.']);
end
end
