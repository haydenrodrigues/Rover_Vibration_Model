function checkEngineV2(which, logFile)
% Exercises the engine additions of 30 Nov 2026 on the study geometries.
%   'optc_springs'  Option C 50/50 with the bows as extraSprings (merged patch, now preloaded)
%   'optc_contact'  Option C 50/50 with the bows as sliding contacts (lift-off + Dahl friction)
%   'fork_stops'    fork design point + four lateral / fore-aft stops, slopes, clearance allowance
%   'fork_payload'  fork, springs sized for the empty box, 2 kg payload, full staged solve
here = fileparts(mfilename('fullpath'));
repo = fullfile(here,'..','..');
addpath(repo);
geoDir = fullfile(here,'..','2026-11-28_raised_mount');
diary(logFile); c0 = onCleanup(@() diary('off'));
fprintf('=== checkEngineV2 %s  %s ===\n', which, datestr(now));
in = defaultInputs;
in.isolationCriterion = 'transmissibility';
in.solveStiffness = false; in.solveDamping = false; in.findWindow = false;
in.damping.zeta = 0.04;
in.progressFcn = @(s) fprintf('%s\n',s);
m4 = 3.91/4;
switch which
    case {'optc_springs','optc_contact'}
        in.geometryFile = fullfile(geoDir,'cad_optc');
        in.mounts.axialK = 784.2; in.mounts.shearK = 941.9;
        kz = 1672.2; cz = 2*0.04*sqrt(kz*m4);
        P = [0.080 -0.001 0.04132; -0.080 -0.001 0.04132];
        if strcmp(which,'optc_springs')
            in.extraSprings = [P, repmat([0 0 kz 0 0 cz],2,1)];
        else
            names = {'bow ZP crest','bow ZN crest'};
            for i = 1:2
                in.contacts(i).pos = P(i,:); in.contacts(i).normal = [0 0 1];
                in.contacts(i).kn = kz; in.contacts(i).cn = cz; in.contacts(i).preload = 'auto';
                in.contacts(i).mu = 0.07; in.contacts(i).kt = 5e4; in.contacts(i).name = names{i};
            end
            in.sineDwell = struct('freqHz',[5 14],'accel',[0.2 0.5 2 5],'axes',[1 2],'cycles',50,'keepCycles',10);
        end
    case 'fork_stops'
        in.geometryFile = fullfile(geoDir,'cad_fork_iso');
        in.mounts.axialK = 1568.4; in.mounts.shearK = 1883.8;
        % elastomer stops at mid-length on both side walls and on both end walls, 3 mm gap
        S = struct('pos',{[0 0.071 0.055],[0 -0.073 0.055],[0.150 0 0.055],[-0.150 0 0.055]}, ...
            'dir',{[0 1 0],[0 -1 0],[1 0 0],[-1 0 0]},'gap',3e-3,'k',3e4,'c',20, ...
            'name',{'side +y','side -y','end +x','end -x'});
        in.stops = S;
        in.slopes = [10 0; 0 10; 20 0; 0 20; 45 0; 0 45];
        in.clearanceAllowance.fabrication = 0.5e-3;
        in.clearanceAllowance.deltaT = 60;      % K, assembly to worst operating temperature
    case 'fork_payload'
        in.geometryFile = fullfile(geoDir,'cad_fork_iso');
        in.addedBodies = [2, 0, -0.001, 0.0823+0.060, 0.300, 0.126, 0.120];
        in.preloadBasis = 'box';
        in.solveStiffness = true; in.solveDamping = true; in.findWindow = true;
        in.damping.zetaGrid = [0.04 0.08 0.13 0.20];
    otherwise
        error('unknown check %s', which);
end
t = tic;
d = computeDesign(in);
fprintf('computeDesign took %.0f s\n', toc(t));
printDesignReport(d);
end
