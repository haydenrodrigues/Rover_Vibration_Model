function best = runForkStaged(geo, logFile)
% Solve with one computeDesign call per candidate zeta so progress and
% timing are logged as each candidate finishes. Return the selected design.
% Per zeta: stiffest isolating stiffness -> gravity cases -> feasibility window.
% Choose the widest window kMax/kMin, or the best clearance/travel margin
% if no window opens.
here = fileparts(mfilename('fullpath'));
addpath(fullfile(here,'..','..'));
base = defaultInputs;
base.isolationCriterion = 'transmissibility';
base.geometryFile = fullfile(here, geo);
base.solveDamping = false;
base.freqGrid = unique([base.freqGrid(:); 10; 11; 12; 14; 25]);
z = base.damping.zetaGrid;
say(logFile, sprintf('STAGED %s | %d zeta candidates | start %s', geo, numel(z), datestr(now,'HH:MM:SS')));
bestScore = -inf; best = [];
bestMargin = -inf; fallback = [];
for i = 1:numel(z)
    in = base; in.damping.zeta = z(i);
    t = tic;
    try
        d = computeDesign(in);
        g = all(cell2mat(struct2cell(d.gates)));
        w = nan(1,2);
        if isstruct(d.window) && isfield(d.window,'axialK'), w = d.window.axialK; end
        score = log(w(2)/w(1));
        say(logFile, sprintf('STAGED zeta %.2f | %6.1f s | kA %.1f kS %.1f | gates %d | window %s | minGap %.2f mm', ...
            z(i), toc(t), d.stiffness.axialK(1), d.stiffness.shearK(1), g, mat2str(round(w)), ...
            1e3*min([d.cases.sampledGapLowerBound])));
        if isfinite(score) && score > bestScore
            best = d;
            bestScore = score;
        end
        if all([d.cases.stableModes]) && all(arrayfun(@(c) c.gates.seated,d.cases))
            gapMargin = [d.cases.sampledGapLowerBound] - [d.cases.clearanceAllowance] - in.minGap;
            strokeMargin = in.travelBudget - max([d.cases.compressionStroke; d.cases.reboundStroke],[],1);
            margin = min([gapMargin, strokeMargin]);
            if margin > bestMargin
                fallback = d;
                bestMargin = margin;
            end
        end
    catch err
        say(logFile, sprintf('STAGED zeta %.2f | %6.1f s | FAILED: %s', z(i), toc(t), err.message));
    end
end
if ~isempty(best)
    rule = 'widest window';
elseif ~isempty(fallback)
    best = fallback;
    rule = 'largest travel/clearance margin (no open window)';
else
    say(logFile, 'STAGED no seated, stable design point found');
end
if ~isempty(best)
    say(logFile, sprintf('STAGED best zeta %.2f (%s) | done %s', best.damping.zeta, rule, datestr(now,'HH:MM:SS')));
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
