function runForkStaged(geo, logFile)
% Same solve as runFork(geo,1.2,true), split into one computeDesign call per
% candidate zeta so progress and timing are written as it goes.
% Per zeta: stiffest isolating stiffness -> gravity cases -> feasibility window.
% Best zeta = widest window kMax/kMin (the rule solveDamping uses).
here = fileparts(mfilename('fullpath'));
addpath(fullfile(here,'..','..'));
base = defaultInputs;
base.isolationCriterion = 'transmissibility';
base.geometryFile = fullfile(here, geo);
base.solveDamping = false;
z = base.damping.zetaGrid;
say(logFile, sprintf('STAGED %s | %d zeta candidates | start %s', geo, numel(z), datestr(now,'HH:MM:SS')));
score = -inf(size(z)); best = [];
for i = 1:numel(z)
    in = base; in.damping.zeta = z(i);
    t = tic;
    try
        d = computeDesign(in);
        g = all(cell2mat(struct2cell(d.gates)));
        w = nan(1,2);
        if isstruct(d.window) && isfield(d.window,'axialK'), w = d.window.axialK; end
        score(i) = log(w(2)/w(1)); if ~isfinite(score(i)), score(i) = -inf; end
        say(logFile, sprintf('STAGED zeta %.2f | %6.1f s | kA %.1f kS %.1f | gates %d | window %s | minGap %.2f mm', ...
            z(i), toc(t), d.stiffness.axialK(1), d.stiffness.shearK(1), g, mat2str(round(w)), ...
            1e3*min([d.cases.sampledGapLowerBound])));
        if score(i) == max(score), best = d; end
    catch err
        say(logFile, sprintf('STAGED zeta %.2f | %6.1f s | FAILED: %s', z(i), toc(t), err.message));
    end
end
[~,k] = max(score);
say(logFile, sprintf('STAGED best zeta %.2f (widest window) | done %s', z(k), datestr(now,'HH:MM:SS')));
if ~isempty(best)
    for c = best.cases
        say(logFile, sprintf('STAGED %s gap %.2f mm static %.2f | rot %.2f | Tworst 10/14/25 %s | modes %s Hz', c.caseName, ...
            1e3*c.sampledGapLowerBound, 1e3*c.staticGapLowerBound, c.maxRelRotationDeg, ...
            mat2str(round(c.Tworst,3)), mat2str(round(c.modeHz(:).',2))));
    end
end
end

function say(f, s)
fid = fopen(f,'a'); fprintf(fid,'%s\n',s); fclose(fid); fprintf('%s\n',s);
end
