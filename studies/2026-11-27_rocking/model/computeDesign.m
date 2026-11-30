function design = computeDesign(in)
% Design engine for the 7A enclosure isolators. No console output, no figures.
%   design = computeDesign(inputs)   inputs from defaultInputs (missing fields take defaults)
%
% Inverse mode (inputs.solveStiffness = true):
%   excitations + transmissibility targets -> natural-frequency ceilings
%   -> governing f_n per axis -> 1-DOF seed stiffness -> solve [axialK, shearK]
%   so every mode clears its ceiling and T meets its target in every gravity case,
%   then check travel/clearance gates in the time domain and locate the
%   feasibility window  f_n_min (travel/clearance/stability) <= f_n <= ceiling.
% Forward mode (false): analyse inputs.mounts as given.
% Damping (inputs.solveDamping = true): the damping ratio is also an output.
%   Each candidate zeta gets its own ceilings and stiffness solve; the chosen
%   zeta gives the widest stiffness window (or, if none has one, the largest
%   travel/clearance margin).
%
% Front-ends: Rover_6DOF_STEP (console + figures). A GUI should call this too.

if nargin < 1 || isempty(in), in = struct(); end
defaults = defaultInputs;
in = mergeStruct(defaults,in);
cad = loadGeometry(in);
added = in.addedBodies;
if isempty(added), added = zeros(0,7); end
assert(isnumeric(added) && size(added,2)==7 && all(isfinite(added(:))) && ...
    all(added(:,1)>0) && all(all(added(:,5:7)>0)), ...
    'Each added body needs a positive mass and three positive dimensions.');
in.addedBodies = added;

%% Mass properties
[mass,cg,Icg] = massProperties(cad,in.density,added);
geo.mass = mass;
geo.cg = cg;
geo.Icg = Icg;
geo.topLocal = cad.bodyPin - cg.';
geo.basePins = cad.basePin;
geo.referenceGaps = cad.bodyPin - cad.basePin;
geo.sensor = cad.sensor(:);
if ~isempty(in.sensor), geo.sensor = in.sensor(:); end

synthetic = isempty(in.chassisMotion);
if synthetic
    motion = @(t) demoMotion(t,in.duration,in.chirpHz);
else
    motion = in.chassisMotion;
end
m0 = motion(0);
assert(isequal(size(m0),[6 2]) && all(m0(:)==0), ...
    'chassisMotion(0) must return a zero 6-by-2 position/velocity matrix.');

%% Damping ratio (design output when in.solveDamping): outer loop over zeta
dampingSearch = [];
if in.solveStiffness && in.solveDamping
    assert(strcmpi(in.damping.mode,'ratio'),'solveDamping needs damping.mode = ''ratio''.');
    dampingSearch = solveDamping(geo,in,motion,cad);
    in.damping.zeta = dampingSearch.zeta;
end

%% Steps 1-3: ceilings and governing target per axis
spec = excitationSpec(in);

%% Step 4: 1-DOF seed  k_tot = m (2 pi f_n)^2, shared by four mounts
seed = seedStiffness(spec,mass);

%% Steps 5-6: solve stiffness (or take it as given)
search = [];
if in.solveStiffness
    search = solveStiffness(geo,spec,in,seed);
    kA = search.axialK;
    kS = search.shearK;
else
    kA = in.mounts.axialK;
    kS = in.mounts.shearK;
end
mounts = buildMounts(geo,kA,kS,in);
cases = runCases(geo,mounts,spec,in,motion,cad,1);

window = [];
if in.solveStiffness && in.findWindow
    window = feasibilityWindow(geo,spec,in,motion,cad,search,cases);
end

%% Step 7: outputs
gateNames = fieldnames(cases(1).gates);
for k = 1:numel(gateNames)
    gates.(gateNames{k}) = all(arrayfun(@(c) c.gates.(gateNames{k}),cases));
end

design.inputs = in;
design.provisional = [provisionalNotes(in,defaults,synthetic), geometryNotes(cad)];
design.mass = mass;
design.referenceCG = cg;
design.referenceInertiaCG = Icg;
design.spec = spec;
design.seed = seed;
design.mounts = mounts;
design.stiffness = struct('axialK',mounts.axialK,'shearK',mounts.shearK, ...
    'ratio',mounts.shearK(1)/mounts.axialK(1),'axialC',mounts.axialC,'shearC',mounts.shearC, ...
    'zeroForcePinLength',mounts.zeroForcePinLength,'preloadForce',mounts.preloadForce);
design.search = search;
design.dampingSearch = dampingSearch;
design.damping = struct('zeta',in.damping.zeta,'solved',in.solveStiffness && in.solveDamping, ...
    'axialC',mounts.axialC,'shearC',mounts.shearC);
design.window = window;
design.cases = cases;
design.spring = springSummary(cases,in);
design.gates = gates;
design.pass = all(cell2mat(struct2cell(gates)));
design.cad = cad;
end

%% ===================== geometry source =====================
function cad = loadGeometry(in)
% Live Fusion export (cad_live/) when present, else the frozen .mat snapshot.
src = in.geometryFile;
if isfolder(src) && ~isfile(fullfile(src,'geometry.json'))
    warning('computeDesign:noLiveCad', ['No Fusion export in %s yet: using the snapshot %s. ' ...
        'Start the RoverVibrationLink add-in in Fusion and save the assembly to link it.'], ...
        src,in.snapshotFile);
    src = in.snapshotFile;
end
cad = loadCadGeometry(src,in.includeAttached);
end

%% ===================== design layer =====================
function spec = excitationSpec(in)
E = in.excitations;
assert(isnumeric(E) && size(E,2)==3 && size(E,1)>=1 && all(E(:,1)>0) && all(E(:,2)>0) && ...
    all(ismember(E(:,3),0:6)), 'excitations rows must be [f_exc>0, T_target>0, axis in 0..6].');
assert(in.margin > 0 && in.margin <= 1,'margin must be in (0,1].');
zeta = 0;
if strcmpi(in.damping.mode,'ratio'), zeta = in.damping.zeta; end
spec.f = E(:,1).';
spec.T = E(:,2).';
spec.axis = E(:,3).';
spec.zeta = zeta;
spec.r = arrayfun(@(T) ceilingRatio(T,zeta),spec.T);
spec.ceiling = spec.f./spec.r;                  % f_n,max for each excitation
axisCeiling = inf(1,6);                         % x y z rx ry rz
for i = 1:numel(spec.f)
    if spec.axis(i) == 0
        axisCeiling = min(axisCeiling,spec.ceiling(i));
    else
        axisCeiling(spec.axis(i)) = min(axisCeiling(spec.axis(i)),spec.ceiling(i));
    end
end
spec.axisCeiling = axisCeiling;
spec.governingHz = in.margin*axisCeiling;       % design target per axis
[~,spec.binding] = min(spec.ceiling);
spec.margin = in.margin;
end

function r = ceilingRatio(T,zeta)
% Frequency ratio r = f_exc/f_n at which base-excitation T equals the target.
% Undamped: r = sqrt(1 + 1/T). With damping, solve the damped curve above sqrt(2).
r = sqrt(1 + 1/T);
if zeta > 0 && T < 1
    Tr = @(r) sqrt((1+(2*zeta*r)^2)/((1-r^2)^2+(2*zeta*r)^2)) - T;
    if Tr(1e3) > 0
        error('Transmissibility target %.3g is unreachable with damping ratio %.3g.',T,zeta);
    end
    r = fzero(Tr,[sqrt(2) 1e3]);
end
end

function seed = seedStiffness(spec,mass)
seed.fTarget = spec.governingHz(3);              % vertical governs sag and travel
if ~isfinite(seed.fTarget), seed.fTarget = min(spec.governingHz); end
seed.kTot = mass*(2*pi*seed.fTarget)^2;
seed.axialK = seed.kTot/4;
seed.shearK = seed.axialK;
end

function ds = solveDamping(geo,in,motion,cad)
% Damping trades resonant travel (wants more) against isolation above
% resonance (wants less: T rises with zeta for r > sqrt(2)).
% For each candidate zeta: ceilings -> stiffest isolating stiffness k_max(zeta)
% -> time-domain gates there -> if they pass, soft end k_min(zeta).
% Choose the zeta with the widest window k_max/k_min, the most tolerance on
% spring rate and damper scatter. If no zeta has a window, choose the one with
% the largest worst-case length margin (clearance or travel).
z = sort(in.damping.zetaGrid(:).');
assert(all(z > 0 & z < 1),'damping.zetaGrid must lie in (0,1).');
n = numel(z);
nanRow = nan(1,n);
ds = struct('zetaGrid',z,'ceilingHz',nanRow,'axialKMax',nanRow,'shearKMax',nanRow, ...
    'ratio',nanRow,'axialKMin',nanRow,'minGap',nanRow,'maxStroke',nanRow, ...
    'maxRotationDeg',nanRow,'margin',-inf(1,n),'gatesPass',false(1,n),'failed',{cell(1,n)});
for i = 1:n
    trial = in;
    trial.damping.zeta = z(i);
    try
        spec = excitationSpec(trial);
        ds.ceilingHz(i) = min(spec.axisCeiling);
        s = solveStiffness(geo,spec,trial,seedStiffness(spec,geo.mass));
        m = buildMounts(geo,s.axialK,s.shearK,trial);
        c = runCases(geo,m,spec,trial,motion,cad,4);
    catch err
        ds.failed{i} = err.message;
        continue
    end
    ds.axialKMax(i) = s.axialK;
    ds.shearKMax(i) = s.shearK;
    ds.ratio(i) = s.ratio;
    ds.minGap(i) = min([c.sampledGapLowerBound]);
    ds.maxStroke(i) = max([c.compressionStroke; c.reboundStroke],[],'all');
    ds.maxRotationDeg(i) = max([c.maxRelRotationDeg]);
    ds.margin(i) = gateMargin(c,trial);
    ds.gatesPass(i) = all(arrayfun(@(x) softGatesPass(x),c));
    if ds.gatesPass(i)
        w = feasibilityWindow(geo,spec,trial,motion,cad,s,c);
        ds.axialKMin(i) = w.axialK(1);
    end
end
open = isfinite(ds.axialKMin);
if any(open)
    score = log(ds.axialKMax./ds.axialKMin);
    score(~open) = -inf;
    [~,best] = max(score);
    ds.rule = 'widest stiffness window';
elseif any(isfinite(ds.margin))
    [~,best] = max(ds.margin);
    ds.rule = 'largest travel/clearance margin (no zeta opens a window)';
else
    error('No damping ratio in zetaGrid gives a stable isolating design: %s',strjoin(ds.failed(~cellfun(@isempty,ds.failed)),' | '));
end
ds.best = best;
ds.zeta = z(best);
ds.onEdge = best == 1 || best == n;
end

function mg = gateMargin(cases,in)
% Worst length margin (m) over clearance and travel; -Inf if unstable or unseated.
mg = inf;
for c = cases
    if ~(c.gates.stableModes && c.gates.seated), mg = -inf; return, end
    mg = min([mg, c.sampledGapLowerBound - in.minGap, ...
        in.travelBudget - max([c.compressionStroke; c.reboundStroke])]);
end
end

function search = solveStiffness(geo,spec,in,seed)
% For each shear/axial ratio, find the stiffest axialK that still meets every
% isolation ceiling in every gravity case. Choose the ratio that maximises the
% lowest mode: the stiffest, least-travel design that still isolates.
ratios = logspace(log10(in.ratioRange(1)),log10(in.ratioRange(2)),21);
grid = seed.axialK*logspace(-1.5,1.5,61);
aMax = nan(size(ratios));
metric = -inf(size(ratios));
okGrid = false(numel(ratios),numel(grid));
capped = false(size(ratios));
for j = 1:numel(ratios)
    for i = 1:numel(grid)
        okGrid(j,i) = isolationCheck(geo,spec,in,grid(i),ratios(j)*grid(i));
    end
    last = find(okGrid(j,:),1,'last');
    if isempty(last), continue; end
    lo = grid(last);
    if last < numel(grid)
        hi = grid(last+1);
        while hi/lo > 1 + 1e-4
            mid = sqrt(lo*hi);
            if isolationCheck(geo,spec,in,mid,ratios(j)*mid), lo = mid; else, hi = mid; end
        end
    else
        capped(j) = true;
    end
    aMax(j) = lo;
    [~,c] = isolationCheck(geo,spec,in,lo,ratios(j)*lo);
    metric(j) = min(arrayfun(@(x) min(x.modeHz),c));
end
if ~any(isfinite(metric))
    error(['No stiffness in the search range meets the isolation ceilings with six stable modes. ' ...
        'Widen ratioRange, add guide stiffness or change the mount layout.']);
end
[~,best] = max(metric);
search = struct('ratios',ratios,'grid',grid,'isolationOK',okGrid,'axialKMax',aMax, ...
    'minModeHz',metric,'best',best,'capped',capped(best), ...
    'axialK',aMax(best),'shearK',ratios(best)*aMax(best),'ratio',ratios(best));
end

function [ok,cases] = isolationCheck(geo,spec,in,kA,kS)
cases = [];
try
    mounts = buildMounts(geo,kA,kS,in);
    cases = runCases(geo,mounts,spec,in,[],[],0);
    ok = all([cases.isolationOK]);
catch
    ok = false;
end
end

function window = feasibilityWindow(geo,spec,in,motion,cad,search,chosen)
% Stiff end: isolation ceiling (search.axialK). Soft end: lowest stiffness at
% the same ratio that still passes stability, seating, clearance, rotation and
% travel. Bisection assumes those gates improve monotonically with stiffness.
rho = search.ratio;
aMax = search.axialK;
okIso = search.isolationOK(search.best,:);
aStable = search.grid(find(okIso,1,'first'));
window.ratio = rho;
window.topGates = chosen(1).gates;
topPass = all(arrayfun(@(c) softGatesPass(c),chosen));
window.empty = ~topPass;
window.softLimit = '';
if ~topPass
    aMin = NaN;
    failed = {};
    for c = chosen
        f = fieldnames(c.gates);
        bad = f(~cell2mat(struct2cell(c.gates)));
        failed = [failed; strcat(c.caseName,':',bad)]; %#ok<AGROW>
    end
    window.failedAtCeiling = failed;
else
    window.failedAtCeiling = {};
    if gatePassAt(aStable)
        aMin = aStable;
        window.softLimit = 'stability / search range';
    else
        lo = aStable;
        hi = aMax;
        for it = 1:9
            mid = sqrt(lo*hi);
            if gatePassAt(mid), hi = mid; else, lo = mid; end
        end
        aMin = hi;
        window.softLimit = 'travel / clearance / seating';
    end
end
window.axialK = [aMin aMax];
window.shearK = rho*window.axialK;
window.topModeHz = [NaN NaN];
window.bounceHz = [NaN NaN];
ends = window.axialK;
for e = 1:2
    if ~isfinite(ends(e)), continue; end
    m = buildMounts(geo,ends(e),rho*ends(e),in);
    c = runCases(geo,m,spec,in,[],[],0);
    window.topModeHz(e) = max(arrayfun(@(x) max(x.modeHz),c));
    window.bounceHz(e) = c(1).modeHz(c(1).bounceMode);
end
window.ceilingHz = min(spec.axisCeiling);
window.designCeilingHz = spec.margin*window.ceilingHz;

    function ok = gatePassAt(a)
        try
            trialMounts = buildMounts(geo,a,rho*a,in);
            trialCases = runCases(geo,trialMounts,spec,in,motion,cad,4);
            ok = all(arrayfun(@(x) softGatesPass(x),trialCases));
        catch
            ok = false;
        end
    end
end

function ok = softGatesPass(c)
g = c.gates;
ok = g.stableModes && g.seated && g.clearance && g.rotation && g.travel;
end

function notes = provisionalNotes(in,d,synthetic)
notes = {};
if synthetic
    notes{end+1} = 'Chassis motion is the synthetic chirp: travel, clearance and seating results are provisional until the measured 30 mm step-test input is supplied.';
end
if all(in.excitations(:,3)==0)
    notes{end+1} = 'Every excitation is applied to all axes. Assign axes once the measured spectra are available.';
end
if strcmpi(in.damping.mode,'ratio') && ~(in.solveStiffness && in.solveDamping) && isequal(in.damping.zeta,d.damping.zeta)
    notes{end+1} = sprintf('Damping ratio %.2f is a placeholder.',in.damping.zeta);
end
if isequal(in.travelBudget,d.travelBudget)
    notes{end+1} = sprintf('Travel budget %.1f mm is a placeholder.',1000*in.travelBudget);
end
if isequal(in.density.groups,d.density.groups) || isequal(in.density.gasket,d.density.gasket)
    notes{end+1} = 'Gasket and seat/pin densities are placeholders; confirm with the BOM.';
end
end

function notes = geometryNotes(cad)
s = cad.source;
notes = {};
if strcmp(s.type,'snapshot')
    notes{end+1} = sprintf('Geometry is the frozen snapshot %s, not the live Fusion assembly.',s.file);
    return
end
if s.isModified
    notes{end+1} = 'Geometry was exported from unsaved Fusion edits.';
end
if s.referencesOutOfDate
    notes{end+1} = 'The Fusion assembly had out-of-date external references at export.';
end
if startsWith(s.sensorSource,'default')
    notes{end+1} = 'Sensor point is the default lid location; add a construction point named SENSOR in Fusion to drive it from CAD.';
end
end

function s = springSummary(cases,in)
s.peakStroke = max([cases.compressionStroke],[],'all');
s.peakRebound = max([cases.reboundStroke],[],'all');
s.peakCompressionFromFree = max([cases.peakCompressionFromFree],[],'all');
s.maxStaticCompression = max([cases.staticCompression],[],'all');
s.minLoadedCoilAboveSolid = s.peakStroke + in.springReserve;
s.minFreeCoilAboveSolid = s.peakCompressionFromFree + in.springReserve;
s.unseated = any(isfinite([cases.firstUnseatedTime]));
end

%% ===================== forward model =====================
function mounts = buildMounts(geo,kA,kS,in)
mounts.axialK = kA(:).*ones(4,1);
mounts.shearK = kS(:).*ones(4,1);
assert(all(mounts.axialK > 0 & mounts.shearK >= 0), ...
    'Mounts need positive axial stiffness and nonnegative guide stiffness.');
switch lower(in.damping.mode)
    case 'ratio'
        m4 = geo.mass/4;
        mounts.axialC = 2*in.damping.zeta*sqrt(mounts.axialK*m4);
        mounts.shearC = 2*in.damping.zeta*sqrt(mounts.shearK*m4);
    case 'absolute'
        mounts.axialC = in.damping.axialC(:).*ones(4,1);
        mounts.shearC = in.damping.shearC(:).*ones(4,1);
    otherwise
        error('damping.mode must be ''ratio'' or ''absolute''.');
end
% SCRATCH PATCH: extra linear springs [x y z kx ky kz cx cy cz] (installation frame)
mounts.extra = zeros(0,9);
if isfield(in,'extraSprings') && ~isempty(in.extraSprings), mounts.extra = in.extraSprings; end
mounts.cg0 = geo.cg(:);
assert(all(mounts.axialC >= 0 & mounts.shearC >= 0),'Damping must be nonnegative.');
mounts.topLocal = geo.topLocal;
mounts.basePins = geo.basePins;
mounts.referenceGaps = geo.referenceGaps;
L0 = vecnorm(geo.referenceGaps,2,2);
if ischar(in.preload) || isstring(in.preload)
    % Axial forces that hold the first gravity case at the CAD datum
    % (guides unloaded there). Least squares with moments scaled by 1/(0.1 m)
    % so the CG offset is balanced by a front/rear preload split.
    A = zeros(6,4);
    for i = 1:4
        A(:,i) = pointJacobian(geo.topLocal(i,:).').'*(geo.referenceGaps(i,:).'/L0(i));
    end
    W = diag([1 1 1 10 10 10]);
    gDatum = in.preloadGravity;
    if isempty(gDatum), gDatum = in.gravity(1); end
    Fa = pinv(W*A)*(W*[0;0;geo.mass*gDatum;0;0;0]);
    assert(all(Fa > 0),'Auto preload needs every mount in compression at the datum.');
    mounts.preloadForce = Fa;
    mounts.zeroForcePinLength = L0 + Fa./mounts.axialK;
else
    pre = in.preload(:).*ones(4,1);
    mounts.preloadForce = mounts.axialK.*pre;
    mounts.zeroForcePinLength = L0 + pre;
end
end

function cases = runCases(geo,mounts,spec,in,motion,cad,stride)
% stride 0: frequency domain only. stride n: time domain, clearance every n samples.
n = numel(in.gravity);
list = cell(1,n);
for j = 1:n
    c = analyseCase(geo,mounts,spec,in,j,stride > 0);
    if stride > 0
        c = timeResponse(c,geo,mounts,in,motion,cad,stride);
    end
    list{j} = c;
end
cases = [list{:}];
end

function c = emptyCase()
names = {'caseName','gravity','equilibrium','cg','rotation','M','K','C','Kb','Cb','G', ...
    'modeHz','modeShapes','modalDamping','verticalMassFraction','modalEnergy','bounceMode', ...
    'modeLimitHz','stableModes','seatedStatic','modesOK','checkHz','checkAxis','Ttarget', ...
    'T','Taxis','Tworst','Tok','isolationOK','freqGrid','Tcurve','TcurveAxis', ...
    'time','pose','baseMotion','pinLength','staticCompression','compressionStroke', ...
    'reboundStroke','peakCompressionFromFree','maxRelRotationDeg','staticGapLowerBound', ...
    'sampledGapLowerBound','limitingPart','limitingPartID','clearanceMethod','screenStaticGap', ...
    'screenSampledGap','gapTime','gapHistory','gapTimeOfMinimum','gapWitness','staticGapWitness', ...
    'firstUnseatedTime','gates','pass'};
c = cell2struct(cell(numel(names),1),names,1);
end

function c = analyseCase(geo,mounts,spec,in,j,withCurve)
c = emptyCase();
g = in.gravity(j);
c.caseName = in.caseNames{j};
c.gravity = g;
fg = [0; 0; -geo.mass*g];
[p,R,eq] = loadedEquilibrium(geo.cg,mounts,fg);
c.equilibrium = eq;
c.cg = p;
c.rotation = R;
c.seatedStatic = all(eq.length < mounts.zeroForcePinLength);
K = (eq.K + eq.K.')/2;
C = eq.C;
M = blkdiag(geo.mass*eye(3), R*geo.Icg*R.');
[Phi,D] = eig(K,M);
[lambda,order] = sort(diag(D));
Phi = Phi(:,order);
c.stableModes = all(lambda > max(abs(lambda))*1e-9);
wn = sqrt(max(lambda,0));
modalMass = diag(Phi.'*M*Phi);
energy = abs(Phi.*(M*Phi));
energy = energy./sum(energy,1);                % DOF x mode share of modal kinetic energy
pZ = geo.mass*abs(Phi(3,:).').^2./modalMass;
[~,c.bounceMode] = max(pZ);
modeCeiling = inf(6,1);
for i = 1:numel(spec.f)
    if spec.axis(i) == 0
        loaded = true(6,1);
    else
        loaded = energy(spec.axis(i),:).' >= in.participation;
    end
    modeCeiling(loaded) = min(modeCeiling(loaded),spec.ceiling(i));
end
c.M = M; c.K = K; c.C = C;
c.modeHz = wn/(2*pi);
c.modeShapes = Phi;
c.modalDamping = diag(Phi.'*C*Phi)./(2*wn.*modalMass);
c.verticalMassFraction = pZ;
c.modalEnergy = energy;
c.modeLimitHz = in.margin*modeCeiling;
c.modesOK = c.stableModes && all(c.modeHz <= c.modeLimitHz);

% Absolute payload coordinates at the loaded CG. G maps rigid chassis motion
% to that CG; chassis rotation tilts gravity by skew(fg)*theta.
G = [pointJacobian(p); zeros(3), eye(3)];
Kg = [zeros(3), skew(fg); zeros(3,6)];
c.G = G;
c.Kb = K*G + Kg;
c.Cb = C*G;
S = pointJacobian(R*(geo.sensor-geo.cg));
n = numel(spec.f);
c.checkHz = spec.f;
c.checkAxis = spec.axis;
c.Ttarget = spec.T;
c.T = zeros(1,n);
c.Taxis = zeros(n,3);
c.Tworst = zeros(1,n);
for i = 1:n
    [c.T(i),c.Taxis(i,:),c.Tworst(i)] = responseAt(c,S,2*pi*spec.f(i),spec.axis(i));
end
c.Tok = c.T <= spec.T;
strict = spec.T >= 1;                           % PDS: T < 1, not <= 1
c.Tok(strict) = c.T(strict) < spec.T(strict);
switch lower(in.isolationCriterion)
    case 'ceilings'                             % every loaded mode under its ceiling AND T on target
        c.isolationOK = c.modesOK && c.seatedStatic && all(c.Tok);
    case 'transmissibility'                     % T on target only (the PDS requirement itself)
        c.isolationOK = c.stableModes && c.seatedStatic && all(c.Tok);
    otherwise
        error('isolationCriterion must be ''ceilings'' or ''transmissibility''.');
end
if withCurve
    c.freqGrid = in.freqGrid(:);
    c.Tcurve = zeros(numel(c.freqGrid),1);
    c.TcurveAxis = zeros(numel(c.freqGrid),3);
    for i = 1:numel(c.freqGrid)
        [~,c.TcurveAxis(i,:),c.Tcurve(i)] = responseAt(c,S,2*pi*c.freqGrid(i),0);
    end
end
end

function [Tsel,Taxis,Tworst] = responseAt(c,S,w,axis)
% Chassis acceleration -> sensor acceleration. Tworst is the largest singular
% value over the three translational inputs.
Hq = (c.K - w^2*c.M + 1i*w*c.C)\(c.Kb + 1i*w*c.Cb);
Hs = S*Hq(:,1:3);
Taxis = vecnorm(Hs,2,1);
Tworst = norm(Hs,2);
if axis == 0
    Tsel = Tworst;
elseif axis <= 3
    Tsel = Taxis(axis);
else
    Tsel = norm(Hq(4:6,axis));                  % body rotation per chassis rotation
end
end

function c = timeResponse(c,geo,mounts,in,motion,cad,stride)
K = c.K; C = c.C; M = c.M; Kb = c.Kb; Cb = c.Cb; G = c.G; eq = c.equilibrium;
sampleStep = 1/(40*max([in.inputBandwidthHz, in.chirpHz, c.modeHz.']));
time = linspace(0,in.duration,ceil(in.duration/sampleStep)+1);
rhs = @(t,y) [y(7:12); M\(mountInput(motion(t),Kb,Cb) - C*y(7:12) - K*y(1:6))];
[time,state] = ode45(rhs,time,zeros(12,1), ...
    odeset('RelTol',1e-7,'AbsTol',1e-9,'MaxStep',4*sampleStep));
baseMotion = zeros(numel(time),6);
for k = 1:numel(time)
    mk = motion(time(k));
    baseMotion(k,:) = mk(:,1).';
end
pose = state(:,1:6);
relativePose = pose - baseMotion*G.';
lengths = eq.length.' + relativePose*eq.lengthGradient.';
minLength = min(lengths,[],1).';
maxLength = max(lengths,[],1).';
c.time = time;
c.pose = pose;
c.baseMotion = baseMotion;
c.pinLength = lengths;
c.staticCompression = mounts.zeroForcePinLength - eq.length;
c.compressionStroke = max(0,eq.length-minLength);
c.reboundStroke = max(0,maxLength-eq.length);
c.peakCompressionFromFree = c.staticCompression + c.compressionStroke;
c.maxRelRotationDeg = rad2deg(max(vecnorm(relativePose(:,4:6),2,2)));
firstUnseated = find(any(lengths >= mounts.zeroForcePinLength.',2),1);
c.firstUnseatedTime = NaN;
if ~isempty(firstUnseated), c.firstUnseatedTime = time(firstUnseated); end
% Clearance. 'mesh': exact separation of the posed moving and fixed CAD meshes, so
% the direction of motion counts. 'screen': the old conservative bound (reference
% gap minus the largest displacement in any direction), kept for comparison.
% The field names staticGapLowerBound / sampledGapLowerBound are kept for the app;
% with 'mesh' they hold the measured static and sampled-minimum separations.
[c.screenStaticGap,c.screenSampledGap,screenPart] = ...
    clearanceScreen(cad,geo.cg,c.cg,c.rotation,pose,baseMotion,stride);
c.clearanceMethod = lower(in.clearanceMethod);
switch c.clearanceMethod
    case 'mesh'
        rows = (1:stride:numel(time)).';
        [T,tr] = posedTransforms(geo.cg,c.cg,c.rotation,pose,baseMotion,rows);
        gap = meshClearance(cad,T,tr);
        c.staticGapLowerBound = gap.static;
        c.sampledGapLowerBound = gap.minimum;
        c.limitingPart = gap.part;
        c.gapTime = time(rows);
        c.gapHistory = gap.history;
        c.gapTimeOfMinimum = time(rows(gap.minIndex));
        c.gapWitness = gap.witness;
        c.staticGapWitness = gap.staticWitness;
    case 'screen'
        c.staticGapLowerBound = c.screenStaticGap;
        c.sampledGapLowerBound = c.screenSampledGap;
        c.limitingPart = screenPart;
    otherwise
        error('clearanceMethod must be ''mesh'' or ''screen''.');
end
c.limitingPartID = cad.partID(c.limitingPart);
seated = c.seatedStatic && isempty(firstUnseated);
c.gates = struct( ...
    'isolation',c.isolationOK, ...
    'stableModes',c.stableModes, ...
    'seated',seated, ...
    'clearance',seated && c.sampledGapLowerBound >= in.minGap, ...
    'rotation',c.maxRelRotationDeg < in.maxRotationDeg, ...
    'travel',max([c.compressionStroke; c.reboundStroke]) <= in.travelBudget);
c.pass = all(cell2mat(struct2cell(c.gates)));
end

%% ===================== geometry and mechanics =====================
function [m,g,I] = massProperties(cad,density,added)
% 7A box parts: density.default unless overridden. Assemblies joined to the box in
% Fusion (7B package): the CAD material density, unless their group is overridden.
rho = density.default*ones(size(cad.partVolume));
rho(cad.useCadDensity) = cad.partDensityCAD(cad.useCadDensity);
for i = 1:2:numel(density.groups)
    hit = strcmp(cad.partGroup(:),density.groups{i});
    assert(any(hit),'Density group %s is not in the CAD data.',density.groups{i});
    rho(hit) = density.groups{i+1};
end
rho(logical(cad.isGasket)) = density.gasket;
weights = [rho.*cad.partVolume; added(:,1)];
centers = [cad.partCG; added(:,2:4)];
m = sum(weights);
g = centers.'*weights/m;
I = sum(cad.unitDensityInertia.*reshape(rho,1,1,[]),3);
for i = 1:size(added,1)
    s2 = added(i,5:7).^2;
    I = I + added(i,1)/12*diag(sum(s2)-s2);
end
for i = 1:numel(weights)
    d = centers(i,:).'-g;
    I = I + weights(i)*((d.'*d)*eye(3) - d*d.');
end
assert(all(eig(I)>0),'Moving inertia tensor must be positive definite.');
end

function [staticBound,minBound,limitingPart] = clearanceScreen(cad,g,p,R,pose,base,stride)
% Reference CAD separation minus each part's greatest rigid displacement:
% a conservative lower bound on clearance at each sampled pose.
n = numel(cad.referenceGap);
corners = reshape(permute(cad.partBox,[2 1 3]),3,8*n) - g;
minBound = inf;
limitingPart = 1;
for i = 1:stride:size(pose,1)
    rb = rotationMatrix(base(i,4:6).');
    transform = rb.'*rotationMatrix(pose(i,4:6).')*R;
    translation = rb.'*(p + pose(i,1:3).' - base(i,1:3).') - g;
    delta = (transform-eye(3))*corners + translation;
    maxMotion = max(reshape(vecnorm(delta,2,1),8,n),[],1).';
    [current,id] = min(cad.referenceGap-maxMotion);
    if i == 1, staticBound = current; end
    if current < minBound
        minBound = current;
        limitingPart = id;
    end
end
end

function [T,t] = posedTransforms(g,p,R,pose,base,rows)
% Moving-body poses in the chassis frame, x' = T*x + t, for the given time rows.
% Same rigid motion as clearanceScreen: x' = g + transform*(x - g) + translation.
K = numel(rows);
T = zeros(3,3,K);
t = zeros(3,K);
for k = 1:K
    i = rows(k);
    rb = rotationMatrix(base(i,4:6).');
    T(:,:,k) = rb.'*rotationMatrix(pose(i,4:6).')*R;
    t(:,k) = rb.'*(p + pose(i,1:3).' - base(i,1:3).') - T(:,:,k)*g;
end
end

function [p,R,eq] = loadedEquilibrium(p,mounts,fg)
R = eye(3);
scale = [1; 1; 1; 10; 10; 10];                  % torque residual in force-like units
for iter = 1:35
    eq = mountState(p,R,mounts,fg);
    residual = norm(scale.*eq.residual);
    if residual < 1e-7
        return
    end
    if rcond(eq.K) < 1e-12
        error('Cannot solve gravity equilibrium with singular mount stiffness. Check the restraints.');
    end
    dq = eq.K\eq.residual;
    for factor = 2.^-(0:10)
        trialP = p + factor*dq(1:3);
        trialR = rotationMatrix(factor*dq(4:6))*R;
        trial = mountState(trialP,trialR,mounts,fg);
        if norm(scale.*trial.residual) < residual
            break
        end
    end
    if norm(scale.*trial.residual) >= residual
        error('Could not find a loaded equilibrium. Check the mount geometry and stiffness.');
    end
    p = trialP;
    R = trialR;
end
error('Gravity equilibrium did not converge. Check the mount geometry and stiffness.');
end

function s = mountState(p,R,m,fg)
s.residual = [fg; zeros(3,1)];
s.K = zeros(6);
s.C = zeros(6);
s.length = zeros(4,1);
s.axes = zeros(4,3);
s.gaps = zeros(4,3);
s.force = zeros(4,3);
s.axialForce = zeros(4,1);
s.axialRows = zeros(4,6);
s.lengthGradient = zeros(4,6);
for i = 1:4
    r = R*m.topLocal(i,:).';
    dr = p+r-m.basePins(i,:).';
    L = norm(dr);
    dr0 = m.referenceGaps(i,:).';
    L0 = norm(dr0);
    assert(min(L,L0) > 1e-9,'Mount %d has coincident pin centres.',i);
    n = dr/L;
    n0 = dr0/L0;
    guidePlane = eye(3)-n0*n0.';
    axial = n*n.';
    compression = m.zeroForcePinLength(i)-L;
    seated = compression > 0;
    Fa = m.axialK(i)*max(0,compression);
    F = Fa*n - m.shearK(i)*guidePlane*(dr-dr0);
    B = pointJacobian(r);
    % Compression softens motion perpendicular to the pin-to-pin axis.
    kt = seated*m.axialK(i)*axial - Fa/L*(eye(3)-axial) + m.shearK(i)*guidePlane;
    ct = m.axialC(i)*axial + m.shearC(i)*guidePlane;
    s.residual = s.residual + B.'*F;
    s.K = s.K + B.'*kt*B;
    % The torque arm rotates with the body; symmetric at equilibrium.
    s.K(4:6,4:6) = s.K(4:6,4:6) + dot(r,F)*eye(3) - r*F.';
    s.C = s.C + B.'*ct*B;
    s.length(i) = L;
    s.axes(i,:) = n.';
    s.gaps(i,:) = dr.';
    s.force(i,:) = F.';
    s.axialForce(i) = Fa;
    s.lengthGradient(i,:) = n.'*B;
    s.axialRows(i,:) = sqrt(seated*m.axialK(i))*s.lengthGradient(i,:);
end
for j = 1:size(m.extra,1)
    r0 = m.extra(j,1:3).' - m.cg0;
    r = R*r0;
    d = p + r - m.cg0 - r0;
    Kd = diag(m.extra(j,4:6)); Cd = diag(m.extra(j,7:9));
    Bj = pointJacobian(r);
    F = -Kd*d;
    s.residual = s.residual + Bj.'*F;
    s.K = s.K + Bj.'*Kd*Bj;
    s.C = s.C + Bj.'*Cd*Bj;
end
end

function B = pointJacobian(r)
B = [eye(3), -skew(r)];
end

function S = skew(r)
S = [0 -r(3) r(2); r(3) 0 -r(1); -r(2) r(1) 0];
end

function R = rotationMatrix(theta)
a = norm(theta);
S = skew(theta);
if a < 1e-8
    R = eye(3) + S + S*S/2;
else
    R = eye(3) + sin(a)/a*S + (1-cos(a))/a^2*(S*S);
end
end

function motion = demoMotion(t,T,f)
% Synthetic six-axis chirp: smooth start/end and distinct phases per channel.
a = [0.5e-3; 0.5e-3; 0.5e-3; deg2rad([0.10; 0.10; 0.10])];
phase = 2*pi*(f(1)*t + diff(f)*t^2/(2*T)) + (0:5).'*pi/3;
phaseRate = 2*pi*(f(1) + diff(f)*t/T);
env = sin(pi*t/T)^2;
envRate = pi/T*sin(2*pi*t/T);
motion = [a.*env.*sin(phase), a.*(envRate.*sin(phase) + env*phaseRate.*cos(phase))];
end

function F = mountInput(motion,Kb,Cb)
F = Kb*motion(:,1) + Cb*motion(:,2);
end

function a = mergeStruct(a,b)
f = fieldnames(b);
for k = 1:numel(f)
    if isstruct(b.(f{k})) && isfield(a,f{k}) && isstruct(a.(f{k}))
        a.(f{k}) = mergeStruct(a.(f{k}),b.(f{k}));
    else
        a.(f{k}) = b.(f{k});
    end
end
end
