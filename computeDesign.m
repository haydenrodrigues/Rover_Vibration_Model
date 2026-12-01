function design = computeDesign(in)
% Design engine for the 7A enclosure isolators. No figures. Set progressFcn for updates.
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
% Extra load paths besides the four inclined mounts (all optional, see defaultInputs):
%   extraSprings  linear springs/dampers, e.g. leaves or inboard coils
%   stops         compliant bump-stops: one-sided, engage after a gap (piecewise linear)
%   contacts      sliding contacts with preload, lift-off and Coulomb (Dahl) friction,
%                 e.g. Option C bow crests on the crossbars
%   slopes        static tilt cases (REQ-ROV-10); sway, stop loads, clearance at the tilt
%   sineDwell     nonlinear sine-dwell transmissibility (amplitude dependent with friction)
% Stops and contacts are nonlinear: the time-domain response integrates them exactly;
% modes and the frequency-domain T use their linearisation at the loaded equilibrium.
%
% Front-ends: Rover_6DOF_STEP (console + figures) and IsolatorDesigner (GUI).

if nargin < 1 || isempty(in), in = struct(); end
defaults = defaultInputs;
in = mergeStruct(defaults,in);
say(in,'loading geometry');
history = [];
if ~isempty(in.fusionVersion)
    assert(strlength(in.cadModel) == 0,'Select either fusionVersion or cadModel for this run.');
    [in.geometryFile,history] = roverFusionVersion(in.fusionVersion,in.progressFcn);
elseif strlength(in.cadModel) > 0
    models = roverCadModels();
    model = models(strcmp({models.id},in.cadModel));
    assert(isscalar(model),'Unknown CAD model "%s". See roverCadModels.',in.cadModel);
    assert(model.available,'The selected CAD export "%s" is incomplete: %s.',model.label,model.path);
    in.geometryFile = model.path;
end
if isempty(history)
    cad = loadGeometry(in);
else
    cad = loadCadGeometry(in.geometryFile,in.includeAttached);
    assert(isequal(cad.source.version,history.number) && ~cad.source.isModified, ...
        'The analysis geometry no longer matches the selected saved Fusion version.');
    cad.source.history = history;
end
cad.source.model = char(in.cadModel);
added = in.addedBodies;
if isempty(added), added = zeros(0,7); end
assert(isnumeric(added) && size(added,2)==7 && all(isfinite(added(:))) && ...
    all(added(:,1)>0) && all(all(added(:,5:7)>0)), ...
    'Each added body needs a positive mass and three positive dimensions.');
in.addedBodies = added;

%% Mass properties
[mass,cg,Icg] = massProperties(cad,in.density,added);
[boxMass,boxCG] = massProperties(cad,in.density,zeros(0,7));
geo.mass = mass;
geo.cg = cg;
geo.Icg = Icg;
geo.boxMass = boxMass;
geo.boxCG = boxCG;
geo.topLocal = cad.bodyPin - cg.';
geo.basePins = cad.basePin;
geo.referenceGaps = cad.bodyPin - cad.basePin;
geo.sensor = cad.sensor(:);
if ~isempty(in.sensor), geo.sensor = in.sensor(:); end
geo.elements = parseElements(in);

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
    say(in,sprintf('solving stiffness at zeta %.2f',in.damping.zeta));
    search = solveStiffness(geo,spec,in,seed);
    kA = search.axialK;
    kS = search.shearK;
else
    kA = in.mounts.axialK;
    kS = in.mounts.shearK;
end
mounts = buildMounts(geo,kA,kS,in);
say(in,'design point: gravity cases, time response, clearance');
cases = runCases(geo,mounts,spec,in,motion,cad,1);

window = [];
if in.solveStiffness && in.findWindow
    say(in,'feasibility window');
    window = feasibilityWindow(geo,spec,in,motion,cad,search,cases);
end

if ~isempty(in.sineDwell)
    say(in,'sine dwell (nonlinear transmissibility)');
    for j = 1:numel(cases)
        cases(j).sineDwell = sineDwell(cases(j),geo,mounts,in);
    end
end

%% Step 7: outputs
gateNames = fieldnames(cases(1).gates);
for k = 1:numel(gateNames)
    gates.(gateNames{k}) = all(arrayfun(@(c) c.gates.(gateNames{k}),cases));
end

design.inputs = in;
design.provisional = [provisionalNotes(in,defaults,synthetic,geo), geometryNotes(cad), caseNotes(cases)];
design.mass = mass;
design.referenceCG = cg;
design.referenceInertiaCG = Icg;
design.boxMass = boxMass;
design.boxCG = boxCG;
design.spec = spec;
design.seed = seed;
design.mounts = mounts;
design.stiffness = struct('axialK',mounts.axialK,'shearK',mounts.shearKNominal, ...
    'ratio',mounts.shearKNominal(1)/mounts.axialK(1),'axialC',mounts.axialC,'shearC',mounts.shearC, ...
    'guideK',mounts.shearK,'lossFactor',mounts.lossFactor, ...
    'zeroForcePinLength',mounts.zeroForcePinLength,'preloadForce',mounts.preloadForce);
design.elements = mounts.el;
design.search = search;
design.dampingSearch = dampingSearch;
design.damping = struct('zeta',in.damping.zeta,'solved',in.solveStiffness && in.solveDamping, ...
    'model',lower(in.damping.model),'reference',lower(in.damping.ratioReference), ...
    'axialC',mounts.axialC,'shearC',mounts.shearC,'lossFactor',mounts.lossFactor, ...
    'modalZeta',[cases.modalDamping]);
design.window = window;
design.cases = cases;
design.spring = springSummary(cases,in);
design.gates = gates;
design.pass = all(cell2mat(struct2cell(gates)));
design.cad = cad;
say(in,sprintf('done: %s',ternary(design.pass,'PASS','FAIL')));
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

%% ===================== extra load paths =====================
function el = parseElements(in)
% Normalise extraSprings, stops and contacts into column-shaped arrays (SI, sim frame).
el.nExtra = 0; el.nStop = 0; el.nContact = 0;
X = in.extraSprings;
if isempty(X), X = zeros(0,9); end
assert(isnumeric(X) && any(size(X,2)==[9 12]) && all(isfinite(X(:))), ...
    'extraSprings rows are [x y z kx ky kz cx cy cz] or [... f0x f0y f0z] (SI, sim frame).');
assert(all(all(X(:,4:9) >= 0)),'extraSprings stiffness and damping must be nonnegative.');
el.nExtra = size(X,1);
el.extraPos = X(:,1:3);
el.extraK = X(:,4:6);
el.extraC = X(:,7:9);
el.extraF0given = size(X,2) == 12;
el.extraF0 = zeros(el.nExtra,3);
if el.extraF0given, el.extraF0 = X(:,10:12); end

S = in.stops;
if isempty(S), S = struct('pos',{},'dir',{},'gap',{},'k',{},'c',{},'name',{}); end
el.nStop = numel(S);
el.stopPos = zeros(el.nStop,3); el.stopDir = zeros(el.nStop,3);
el.stopGap = zeros(el.nStop,1); el.stopK = zeros(el.nStop,1); el.stopC = zeros(el.nStop,1);
el.stopName = cell(el.nStop,1);
for i = 1:el.nStop
    s = S(i);
    d = s.dir(:).'/norm(s.dir);
    assert(s.k > 0 && s.gap >= 0,'Stop %d needs k > 0 and gap >= 0.',i);
    el.stopPos(i,:) = s.pos(:).'; el.stopDir(i,:) = d; el.stopGap(i) = s.gap;
    el.stopK(i) = s.k; el.stopC(i) = getfieldOr(s,'c',0);
    el.stopName{i} = getfieldOr(s,'name',sprintf('stop %d',i));
end

Cn = in.contacts;
if isempty(Cn), Cn = struct('pos',{},'normal',{},'kn',{},'cn',{},'preload',{},'mu',{},'kt',{},'name',{}); end
el.nContact = numel(Cn);
el.conPos = zeros(el.nContact,3); el.conN = zeros(el.nContact,3); el.conT = zeros(el.nContact,3,2);
el.conKn = zeros(el.nContact,1); el.conCn = zeros(el.nContact,1); el.conMu = zeros(el.nContact,1);
el.conKt = zeros(el.nContact,1); el.conAuto = false(el.nContact,1); el.conN0 = zeros(el.nContact,1);
el.conName = cell(el.nContact,1);
for i = 1:el.nContact
    c = Cn(i);
    n = c.normal(:)/norm(c.normal);
    t1 = cross(n,[1;0;0]); if norm(t1) < 0.3, t1 = cross(n,[0;1;0]); end
    t1 = t1/norm(t1); t2 = cross(n,t1);
    el.conPos(i,:) = c.pos(:).'; el.conN(i,:) = n.'; el.conT(i,:,1) = t1.'; el.conT(i,:,2) = t2.';
    el.conKn(i) = c.kn; el.conCn(i) = getfieldOr(c,'cn',0);
    el.conMu(i) = getfieldOr(c,'mu',0); el.conKt(i) = getfieldOr(c,'kt',0);
    p = getfieldOr(c,'preload','auto');
    el.conAuto(i) = ischar(p) || isstring(p);
    if ~el.conAuto(i), el.conN0(i) = p; end
    el.conName{i} = getfieldOr(c,'name',sprintf('contact %d',i));
    assert(c.kn > 0,'Contact %d needs kn > 0.',i);
    assert(el.conMu(i) == 0 || el.conKt(i) > 0,'Contact %d has friction: give kt (presliding stiffness, N/m).',i);
end
assert(any(strcmpi(in.contactLinearization,{'slip','stick'})),'contactLinearization must be ''slip'' or ''stick''.');
el.stick = strcmpi(in.contactLinearization,'stick');
el.nonlinear = el.nStop > 0 || el.nContact > 0;
end

function v = getfieldOr(s,f,d)
v = d;
if isfield(s,f) && ~isempty(s.(f)), v = s.(f); end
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
spec.model = lower(in.damping.model);
spec.r = arrayfun(@(T) ceilingRatio(T,zeta,spec.model),spec.T);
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

function r = ceilingRatio(T,zeta,model)
% Frequency ratio r = f_exc/f_n at which base-excitation T equals the target.
% Undamped: r = sqrt(1 + 1/T). With damping, solve the damped curve above sqrt(2).
% Viscous: T = sqrt((1+(2 zeta r)^2)/((1-r^2)^2+(2 zeta r)^2)) (V eq 5.6).
% Hysteretic, loss factor eta = 2 zeta (same damping at resonance):
%   T = sqrt((1+eta^2)/((1-r^2)^2+eta^2)), which falls as 1/r^2 at high r.
if nargin < 3, model = 'viscous'; end
r = sqrt(1 + 1/T);
if zeta > 0 && T < 1
    if strcmp(model,'hysteretic')
        eta = 2*zeta;
        Tr = @(r) sqrt((1+eta^2)/((1-r^2)^2+eta^2)) - T;
    else
        Tr = @(r) sqrt((1+(2*zeta*r)^2)/((1-r^2)^2+(2*zeta*r)^2)) - T;
    end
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
    t0 = tic;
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
        say(in,sprintf('zeta %.2f (%d/%d): failed after %.0f s: %s',z(i),i,n,toc(t0),err.message));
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
    say(in,sprintf('zeta %.2f (%d/%d): kA %.1f, gap %.2f mm, gates %d, kA min %.1f (%.0f s)', ...
        z(i),i,n,s.axialK,1e3*ds.minGap(i),ds.gatesPass(i),ds.axialKMin(i),toc(t0)));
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
    mg = min([mg, c.sampledGapLowerBound - c.clearanceAllowance - in.minGap, ...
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
ok = g.stableModes && g.seated && g.clearance && g.rotation && g.travel && g.spring;
if isfield(g,'contact'), ok = ok && g.contact; end
end

function notes = provisionalNotes(in,d,synthetic,geo)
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
if ~isempty(in.addedBodies) && strcmpi(in.preloadBasis,'all') && (ischar(in.preload) || isstring(in.preload))
    notes{end+1} = ['Added bodies are included in the auto preload, so the springs are assumed re-set for them ' ...
        '(no extra sag). Set preloadBasis = ''box'' for springs sized for the empty box.'];
end
if geo.elements.nContact > 0
    notes{end+1} = sprintf(['Contacts: modes and frequency-domain T use the ''%s'' linearisation; the time response ' ...
        'and the sine dwell integrate friction (Dahl model, no static/kinetic distinction) and lift-off.'],in.contactLinearization);
end
if geo.elements.nStop > 0
    notes{end+1} = 'Stops: modes and frequency-domain T use the stops engaged at equilibrium; the time response integrates them exactly.';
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

function notes = caseNotes(cases)
notes = {};
for c = cases
    isAll = c.checkAxis == 0;
    over = isAll & max(c.Trot,[],2).' > c.Ttarget;
    if any(over) && ~isempty(c.Trot)
        notes{end+1} = sprintf(['%s: body rotation per chassis rotation exceeds the T target at %s Hz ' ...
            '(worst %.2f). Not gated unless gateRotationInput = true.'],c.caseName, ...
            mat2str(c.checkHz(over)),max(c.Trot(over,:),[],'all')); %#ok<AGROW>
    end
end
if any([cases.meshSkipped])
    notes{end+1} = ['Mesh clearance was skipped (hull travel above meshTravelCap) in at least one case; ' ...
        'the conservative screen bound was used, so the clearance result may be pessimistic.'];
end
if ~isempty(cases(1).springCheck) && ~cases(1).springCheck.checked
    notes{end+1} = 'Spring free/solid length not set: coil fit and buckling are not gated.';
end
end

function s = springSummary(cases,in)
s.peakStroke = max([cases.compressionStroke],[],'all');
s.peakRebound = max([cases.reboundStroke],[],'all');
s.peakCompressionFromFree = max([cases.peakCompressionFromFree],[],'all');
s.maxStaticCompression = max([cases.staticCompression],[],'all');
s.minLoadedCoilAboveSolid = s.peakStroke + in.springReserve;
s.minFreeCoilAboveSolid = s.peakCompressionFromFree + in.springReserve;
s.unseated = any(isfinite([cases.firstUnseatedTime])) || ~all(arrayfun(@(c) c.gates.seated,cases));
s.check = [cases.springCheck];
end

%% ===================== forward model =====================
function mounts = buildMounts(geo,kA,kS,in)
mounts.axialK = kA(:).*ones(4,1);
mounts.shearK = kS(:).*ones(4,1);
assert(all(mounts.axialK > 0 & mounts.shearK >= 0), ...
    'Mounts need positive axial stiffness and nonnegative guide stiffness.');
mounts.shearKNominal = mounts.shearK;
model = lower(in.damping.model);
assert(any(strcmp(model,{'viscous','hysteretic'})),'damping.model must be ''viscous'' or ''hysteretic''.');
mounts.lossFactor = zeros(4,1);                 % hysteretic loss factor per mount (0 = viscous)
switch lower(in.damping.mode)
    case 'ratio'
        % Starting point: each mount as an SDOF carrying a quarter of the mass.
        % With ratioReference = 'bounce' the whole set is rescaled below so the
        % bounce mode has exactly the requested ratio.
        m4 = geo.mass/4;
        mounts.axialC = 2*in.damping.zeta*sqrt(mounts.axialK*m4);
        mounts.shearC = 2*in.damping.zeta*sqrt(mounts.shearK*m4);
        if strcmp(model,'hysteretic'), mounts.lossFactor(:) = 2*in.damping.zeta; end
    case 'absolute'
        assert(strcmp(model,'viscous'),'Hysteretic damping needs damping.mode = ''ratio''.');
        mounts.axialC = in.damping.axialC(:).*ones(4,1);
        mounts.shearC = in.damping.shearC(:).*ones(4,1);
    otherwise
        error('damping.mode must be ''ratio'' or ''absolute''.');
end
assert(all(mounts.axialC >= 0 & mounts.shearC >= 0),'Damping must be nonnegative.');
mounts.topLocal = geo.topLocal;
mounts.basePins = geo.basePins;
mounts.referenceGaps = geo.referenceGaps;
mounts.cg0 = geo.cg(:);
el = geo.elements;
L0 = vecnorm(geo.referenceGaps,2,2);

% Weight the preload must carry at the datum, as a force and a moment about the CG.
switch lower(in.preloadBasis)
    case 'all', W = geo.mass; cgW = geo.cg(:);
    case 'box', W = geo.boxMass; cgW = geo.boxCG(:);
    otherwise, error('preloadBasis must be ''all'' or ''box''.');
end
gDatum = in.preloadGravity;
if isempty(gDatum), gDatum = in.gravity(1); end
Fw = [0;0;W*gDatum];
rhs = [Fw; cross(cgW - geo.cg(:),Fw)];

auto = ischar(in.preload) || isstring(in.preload);
needJoint = el.nExtra > 0 && ~el.extraF0given || any(el.conAuto);
if auto && ~needJoint
    % Axial forces that hold the first gravity case at the CAD datum
    % (guides unloaded there). Least squares with moments scaled by 1/(0.1 m)
    % so the CG offset is balanced by a front/rear preload split.
    A = zeros(6,4);
    for i = 1:4
        A(:,i) = pointJacobian(geo.topLocal(i,:).').'*(geo.referenceGaps(i,:).'/L0(i));
    end
    rhsLeft = rhs - elementDatumWrench(el,geo.cg(:),el.extraF0,el.conN0);
    Wt = diag([1 1 1 10 10 10]);
    Fa = pinv(Wt*A)*(Wt*rhsLeft);
    assert(all(Fa > 0),'Auto preload needs every mount in compression at the datum.');
    mounts.preloadForce = Fa;
    mounts.zeroForcePinLength = L0 + Fa./mounts.axialK;
    extraF0 = el.extraF0; conN0 = el.conN0;
elseif auto
    % Mounts, extra springs and auto-preloaded contacts share the weight in
    % proportion to their stiffness: minimum strain energy sum(F^2/k) subject to
    % static balance at the datum (what a rigid box settling onto all of them does).
    cols = zeros(6,0); kcol = zeros(0,1); who = zeros(0,3);
    for i = 1:4
        cols(:,end+1) = pointJacobian(geo.topLocal(i,:).').'*(geo.referenceGaps(i,:).'/L0(i)); %#ok<AGROW>
        kcol(end+1,1) = mounts.axialK(i); who(end+1,:) = [1 i 0]; %#ok<AGROW>
    end
    if ~el.extraF0given
        for j = 1:el.nExtra
            for d = 1:3
                if el.extraK(j,d) <= 0, continue, end
                e = zeros(3,1); e(d) = 1;
                cols(:,end+1) = pointJacobian(el.extraPos(j,:).' - geo.cg(:)).'*e; %#ok<AGROW>
                kcol(end+1,1) = el.extraK(j,d); who(end+1,:) = [2 j d]; %#ok<AGROW>
            end
        end
    end
    for j = find(el.conAuto).'
        cols(:,end+1) = pointJacobian(el.conPos(j,:).' - geo.cg(:)).'*el.conN(j,:).'; %#ok<AGROW>
        kcol(end+1,1) = el.conKn(j); who(end+1,:) = [3 j 0]; %#ok<AGROW>
    end
    fixedF0 = el.extraF0; fixedN0 = el.conN0; fixedN0(el.conAuto) = 0;
    if ~el.extraF0given, fixedF0 = zeros(el.nExtra,3); end
    rhsLeft = rhs - elementDatumWrench(el,geo.cg(:),fixedF0,fixedN0);
    Kc = diag(kcol);
    F = Kc*cols.'*(pinv(cols*Kc*cols.')*rhsLeft);
    Fa = F(who(:,1)==1);
    assert(all(Fa > 0),'Auto preload needs every mount in compression at the datum.');
    mounts.preloadForce = Fa;
    mounts.zeroForcePinLength = L0 + Fa./mounts.axialK;
    extraF0 = fixedF0; conN0 = fixedN0;
    for r = find(who(:,1)==2).'
        extraF0(who(r,2),who(r,3)) = F(r);
    end
    for r = find(who(:,1)==3).'
        conN0(who(r,2)) = F(r);
    end
    assert(all(conN0 >= 0),'Auto preload pulls a contact into tension: it would lift off at the datum.');
else
    pre = in.preload(:).*ones(4,1);
    mounts.preloadForce = mounts.axialK.*pre;
    mounts.zeroForcePinLength = L0 + pre;
    extraF0 = el.extraF0;
    conN0 = el.conN0;
    assert(~any(el.conAuto),'Contacts with preload ''auto'' need the mounts'' preload = ''auto'' too.');
end
el.extraF0 = extraF0;
el.conN0 = conN0;
mounts.el = el;

% Guide stiffness basis. 'guide': shearK is a separate guide element and the
% compressed pin-ended coil adds its own -F/L lateral softening (mountState).
% 'inSitu': shearK is the lateral rate measured on the loaded coil in place, which
% already includes that softening, so F/L is added back to the guide to avoid
% counting it twice (exact at the preload gravity, approximate in the other case).
switch lower(in.mounts.shearKBasis)
    case 'guide'
    case 'insitu'
        mounts.shearK = mounts.shearKNominal + mounts.preloadForce./L0;
    otherwise
        error('mounts.shearKBasis must be ''guide'' or ''inSitu''.');
end

% Damping reference. The ratio is set on the bounce mode at the preload gravity
% (how a hammer test on the assembled box measures it), not per mount: a per-mount
% ratio from m/4 gives modal ratios well away from the nominal on rocking modes.
% Hysteretic mounts also need an equivalent viscous rate for the time response:
% eta*k/omega_bounce, which matches the loss per cycle at the bounce frequency.
mounts.bounceHz = NaN;
mounts.referenceZeta = NaN;
isRatio = strcmpi(in.damping.mode,'ratio');
if isRatio && (strcmpi(in.damping.ratioReference,'bounce') || strcmp(model,'hysteretic'))
    [wb,zb] = bounceReference(geo,mounts,geo.mass,gDatum);
    mounts.bounceHz = wb/(2*pi);
    if strcmpi(in.damping.ratioReference,'bounce')
        scale = in.damping.zeta/zb;
        mounts.axialC = scale*mounts.axialC;
        mounts.shearC = scale*mounts.shearC;
        mounts.lossFactor = scale*mounts.lossFactor;
        zb = in.damping.zeta;
    elseif ~any(strcmpi(in.damping.ratioReference,{'mount','bounce'}))
        error('damping.ratioReference must be ''bounce'' or ''mount''.');
    end
    if strcmp(model,'hysteretic')
        mounts.axialC = mounts.lossFactor.*mounts.axialK/wb;
        mounts.shearC = mounts.lossFactor.*mounts.shearKNominal/wb;
    end
    mounts.referenceZeta = zb;
end
end

function [wb,zb] = bounceReference(geo,mounts,W,g)
% Bounce-mode natural frequency and modal damping ratio at the preload gravity.
[~,R,eq] = loadedEquilibrium(geo.cg,mounts,[0;0;-W*g]);
K = (eq.K + eq.K.')/2;
M = blkdiag(geo.mass*eye(3), R*geo.Icg*R.');
[Phi,D] = eig(K,M);
lambda = diag(D);
assert(all(lambda > 0),'Damping reference: the mounts give an unstable mode at the preload gravity.');
m = diag(Phi.'*M*Phi);
[~,b] = max(geo.mass*Phi(3,:).'.^2./m);
wb = sqrt(lambda(b));
phi = Phi(:,b);
% Frequency-domain damping: viscous C (hysteretic mounts are not in C) plus D/omega.
zb = (wb*(phi.'*eq.C*phi) + phi.'*eq.D*phi)/(2*wb^2*m(b));
end

function w = elementDatumWrench(el,cg,extraF0,conN0)
% Wrench (about the CG) that preloaded extra springs and contacts exert at the datum.
w = zeros(6,1);
for j = 1:el.nExtra
    w = w + pointJacobian(el.extraPos(j,:).' - cg).'*extraF0(j,:).';
end
for j = 1:el.nContact
    w = w + pointJacobian(el.conPos(j,:).' - cg).'*(conN0(j)*el.conN(j,:).');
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
        if ~isempty(in.slopes) && stride == 1      % final design only, not inside the searches
            c = slopeCheck(c,geo,mounts,in,cad,j);
        end
    end
    list{j} = c;
end
cases = [list{:}];
end

function c = emptyCase()
names = {'caseName','gravity','equilibrium','cg','rotation','M','K','C','Kb','Cb','G', ...
    'modeHz','modeShapes','modalDamping','verticalMassFraction','modalEnergy','bounceMode', ...
    'modeLimitHz','stableModes','seatedStatic','modesOK','checkHz','checkAxis','Ttarget', ...
    'T','Taxis','Tworst','Trot','Tok','isolationOK','freqGrid','Tcurve','TcurveAxis','TrotCurve', ...
    'time','pose','baseMotion','pinLength','staticCompression','compressionStroke', ...
    'reboundStroke','peakCompressionFromFree','maxRelRotationDeg','staticGapLowerBound', ...
    'sampledGapLowerBound','limitingPart','limitingPartID','clearanceMethod','screenStaticGap', ...
    'screenSampledGap','gapTime','gapHistory','gapTimeOfMinimum','gapWitness','staticGapWitness', ...
    'clearanceAllowance','firstUnseatedTime','elementStatic','elementResponse','slope','sineDwell', ...
    'D','Ceq','Db','TrotSensor','TrotSensorCurve','sensorChassis','dwell','meshSkipped','springCheck', ...
    'gates','pass'};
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
c.elementStatic = eq.el;
K = (eq.K + eq.K.')/2;
C = eq.C;
M = blkdiag(geo.mass*eye(3), R*geo.Icg*R.');
c.D = eq.D;
c.Ceq = eq.Ceq;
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
% Modal damping ratio: viscous part plus hysteretic part D/omega (non-proportional
% damping is projected on the undamped modes, which is fine for light damping).
c.modalDamping = (wn.*diag(Phi.'*C*Phi) + diag(Phi.'*eq.D*Phi))./(2*wn.^2.*modalMass);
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
c.Db = c.D*G;
S = pointJacobian(R*(geo.sensor-geo.cg));
% Chassis point at the sensor's loaded position. Chassis rotation inputs act about
% the simulation-frame origin (G above), so a measured rotation input must be
% expressed about the same origin.
c.sensorChassis = p + R*(geo.sensor-geo.cg);
n = numel(spec.f);
c.checkHz = spec.f;
c.checkAxis = spec.axis;
c.Ttarget = spec.T;
c.T = zeros(1,n);
c.Taxis = zeros(n,3);
c.Tworst = zeros(1,n);
c.Trot = zeros(n,3);
for i = 1:n
    [c.T(i),c.Taxis(i,:),c.Tworst(i),c.Trot(i,:),c.TrotSensor(i,:)] = ...
        responseAt(c,S,2*pi*spec.f(i),spec.axis(i),in.gateRotationInput);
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
    nf = numel(c.freqGrid);
    c.Tcurve = zeros(nf,1);
    c.TcurveAxis = zeros(nf,3);
    c.TrotCurve = zeros(nf,3);
    c.TrotSensorCurve = zeros(nf,3);
    for i = 1:nf
        [~,c.TcurveAxis(i,:),c.Tcurve(i),c.TrotCurve(i,:),c.TrotSensorCurve(i,:)] = ...
            responseAt(c,S,2*pi*c.freqGrid(i),0,false);
    end
end
end

function [Tsel,Taxis,Tworst,Trot,TrotSensor] = responseAt(c,S,w,axis,gateRotation)
% Chassis acceleration -> sensor acceleration. Tworst is the largest singular
% value over the three translational inputs. Trot: body rotation per chassis
% rotation about x (roll), y (pitch), z (yaw). TrotSensor: sensor acceleration
% per chassis acceleration at the same point when the chassis rotates about x, y
% or z (the off-CG lid sensor feels chassis pitch and roll as translation); it
% depends on where the rotation axis is (the sim origin) and is reported only.
% With gateRotation, axis 0 ("all axes") takes the worst of Tworst and Trot.
if nargin < 5, gateRotation = false; end
Hq = hq(c,w);
Hs = S*Hq(:,1:3);
Taxis = vecnorm(Hs,2,1);
Tworst = norm(Hs,2);
Trot = vecnorm(Hq(4:6,4:6),2,1);
lever = vecnorm(skew(c.sensorChassis).',2,1);   % |e_k x r| for k = x, y, z
TrotSensor = vecnorm(S*Hq(:,4:6),2,1)./max(lever,1e-3);
TrotSensor(lever < 1e-3) = 0;                    % sensor on the rotation axis: no input there
if axis == 0
    Tsel = Tworst;
    if gateRotation, Tsel = max([Tworst, Trot]); end
elseif axis <= 3
    Tsel = Taxis(axis);
else
    Tsel = Trot(axis-3);
end
end

function H = hq(c,w)
% Steady-state pose of the payload per unit chassis pose (6x6) at frequency w.
% Viscous damping C and hysteretic damping D (imaginary stiffness).
H = (c.K - w^2*c.M + 1i*(w*c.C + c.D))\(c.Kb + 1i*(w*c.Cb + c.Db));
end

function c = timeResponse(c,geo,mounts,in,motion,cad,stride)
eq = c.equilibrium;
el = mounts.el;
Ct = c.C + c.Ceq;                               % time domain: hysteretic mounts as equivalent viscous
c.clearanceAllowance = clearanceAllowance(in,cad);
if ~c.stableModes
    c = skippedResponse(c,mounts,in,'skipped: unstable modes');
    return
end
sampleStep = 1/(40*max([in.inputBandwidthHz, in.chirpHz, c.modeHz.']));
time = linspace(0,in.duration,ceil(in.duration/sampleStep)+1);
opts = odeset('RelTol',1e-7,'AbsTol',1e-9,'MaxStep',4*sampleStep);
if el.nonlinear
    nl = nonlinearModel(c,eq,el,mounts);
    y0 = [zeros(12,1); nl.z0];
    [time,state] = ode45(@(t,y) nonlinearRhs(t,y,motion,nl),time,y0,opts);
    c.elementResponse = elementHistory(time,state,motion,nl);
else
    K = c.K; M = c.M; Kb = c.Kb; Cb = Ct*c.G;
    rhs = @(t,y) [y(7:12); M\(mountInput(motion(t),Kb,Cb) - Ct*y(7:12) - K*y(1:6))];
    [time,state] = ode45(rhs,time,zeros(12,1),opts);
end
baseMotion = zeros(numel(time),6);
for k = 1:numel(time)
    mk = motion(time(k));
    baseMotion(k,:) = mk(:,1).';
end
pose = state(:,1:6);
c.time = time;
c.pose = pose;
c.baseMotion = baseMotion;

% Synthetic input: a swept transient never reaches steady state at the lightly
% damped isolator modes, so add steady resonance dwells at the same amplitudes
% (frequency domain, phases chosen for the worst case). The gates take the worse
% of the transient and the dwells. A measured chassisMotion is used as given.
c.dwell = [];
dwellPose = zeros(0,6); dwellBase = zeros(0,6);
if isempty(in.chassisMotion) && in.steadyStateDwell
    c.dwell = steadyDwell(c,eq,in);
    dwellPose = c.dwell.pose; dwellBase = c.dwell.base;
end
nT = numel(time);
allPose = [pose; dwellPose];
allBase = [baseMotion; dwellBase];
relativePose = allPose - allBase*c.G.';
lengths = eq.length.' + relativePose*eq.lengthGradient.';
c.pinLength = lengths(1:nT,:);
minLength = min(lengths,[],1).';
maxLength = max(lengths,[],1).';
c.staticCompression = mounts.zeroForcePinLength - eq.length;
c.compressionStroke = max(0,eq.length-minLength);
c.reboundStroke = max(0,maxLength-eq.length);
c.peakCompressionFromFree = c.staticCompression + c.compressionStroke;
c.maxRelRotationDeg = rad2deg(max(vecnorm(relativePose(:,4:6),2,2)));
unseatedRows = any(lengths >= mounts.zeroForcePinLength.',2);
firstUnseated = find(unseatedRows(1:nT),1);
c.firstUnseatedTime = NaN;
if ~isempty(firstUnseated), c.firstUnseatedTime = time(firstUnseated); end
% Clearance. 'mesh': exact separation of the posed moving and fixed CAD meshes, so
% the direction of motion counts. 'screen': the conservative bound (reference
% gap minus the largest displacement in any direction), kept for comparison.
% The field names staticGapLowerBound / sampledGapLowerBound are kept for the app;
% with 'mesh' they hold the measured static and sampled-minimum separations.
rowsT = (1:stride:nT).';
rowsD = nT + (1:size(dwellPose,1)).';
[c.screenStaticGap,screenT,partT] = clearanceScreen(cad,geo.cg,c.cg,c.rotation,allPose(rowsT,:),allBase(rowsT,:),1);
c.screenSampledGap = screenT; screenPart = partT;
if ~isempty(rowsD)
    [~,screenD,partD] = clearanceScreen(cad,geo.cg,c.cg,c.rotation,allPose(rowsD,:),allBase(rowsD,:),1);
    if screenD < screenT, c.screenSampledGap = screenD; screenPart = partD; end
end
c.clearanceMethod = lower(in.clearanceMethod);
c.meshSkipped = false;
switch c.clearanceMethod
    case 'mesh'
        % The exact mesh check costs time per pose and grows with travel, so the
        % transient is sampled at 20 points per cycle of the highest mode (the dwells
        % already hold the worst steady phasing at every mode).
        dt = in.duration/max(1,nT-1);
        meshStride = max(stride,floor(1/(20*max(c.modeHz)*dt)));
        rowsT = (1:meshStride:nT).';
        rows = [rowsT; rowsD];
        [T,tr] = posedTransforms(geo.cg,c.cg,c.rotation,allPose,allBase,rows);
        gap = meshClearance(cad,T,tr,struct('maxTravel',in.meshTravelCap));
        if gap.skipped
            % The pair search grows with how far the moving hull travels from the CAD
            % datum (static sag included), so past meshTravelCap it is skipped as too
            % slow. The screen bound used instead is conservative (it can only report
            % less gap), so this can fail a design the mesh check would pass, never the
            % reverse. It does not imply the travel gate fails: that gate measures pin
            % stroke from equilibrium. Flagged in design.provisional.
            c.meshSkipped = true;
            c.clearanceMethod = sprintf('screen (mesh skipped: hull travel %.1f mm from datum > cap %.1f mm)', ...
                1e3*gap.travel,1e3*in.meshTravelCap);
            c.staticGapLowerBound = c.screenStaticGap;
            c.sampledGapLowerBound = c.screenSampledGap;
            c.limitingPart = screenPart;
        else
            c.staticGapLowerBound = gap.static;
            c.sampledGapLowerBound = gap.minimum;
            c.limitingPart = gap.part;
            nRowsT = numel(rowsT);
            c.gapTime = time(rowsT);
            c.gapHistory = gap.history(1:nRowsT);
            c.gapTimeOfMinimum = NaN;           % NaN: the minimum is in a steady dwell
            if gap.minIndex <= nRowsT, c.gapTimeOfMinimum = time(rowsT(gap.minIndex)); end
            if ~isempty(c.dwell), c.dwell.gap = gap.history(nRowsT+1:end); end
            c.gapWitness = gap.witness;
            c.staticGapWitness = gap.staticWitness;
        end
    case 'screen'
        c.staticGapLowerBound = c.screenStaticGap;
        c.sampledGapLowerBound = c.screenSampledGap;
        c.limitingPart = screenPart;
    otherwise
        error('clearanceMethod must be ''mesh'' or ''screen''.');
end
c.limitingPartID = cad.partID(c.limitingPart);
seated = c.seatedStatic && ~any(unseatedRows);
c.springCheck = springCheck(c,in);
c.gates = struct( ...
    'isolation',c.isolationOK, ...
    'stableModes',c.stableModes, ...
    'seated',seated, ...
    'clearance',seated && c.sampledGapLowerBound - c.clearanceAllowance >= in.minGap, ...
    'rotation',c.maxRelRotationDeg < in.maxRotationDeg, ...
    'travel',max([c.compressionStroke; c.reboundStroke]) <= in.travelBudget, ...
    'spring',c.springCheck.ok);
if el.nContact > 0
    c.gates.contact = all(c.elementStatic.conNormal > 0) && all(c.elementResponse.conMinNormal > 0);
end
c.pass = all(cell2mat(struct2cell(c.gates)));
end

function d = steadyDwell(c,eq,in)
% Steady sinusoidal chassis motion at the synthetic amplitudes (all six axes at
% once), at the frequency and input phases that maximise each mount's stroke and
% each mode's response. Returns sampled poses over one cycle of each dwell plus
% the stroke bound sum_j a_j |h_ij| (exact at the dwell, so the poses reach it).
a = syntheticAmplitude();
band = in.chirpHz;
f = in.freqGrid(:);
for k = 1:numel(c.modeHz)
    f = [f; c.modeHz(k)*linspace(0.85,1.15,61).']; %#ok<AGROW>
end
f = unique(f(f >= band(1) & f <= band(2)));
L = eq.lengthGradient;                          % 4x6: pin length per relative pose
nf = numel(f);
strokeF = zeros(4,nf);
for i = 1:nf
    Hrel = hq(c,2*pi*f(i)) - c.G;
    strokeF(:,i) = abs(L*Hrel)*a;
end
[strokeBound,best] = max(strokeF,[],2);
nPh = 16;
ph = 2*pi*(0:nPh-1)/nPh;
labels = {};
freqs = [];
U = zeros(6,0);
for m = 1:4                                    % worst phasing for each mount's stroke
    w = 2*pi*f(best(m));
    h = L(m,:)*(hq(c,w) - c.G);
    U(:,end+1) = a.*exp(-1i*angle(h(:))); %#ok<AGROW>
    freqs(end+1) = f(best(m)); %#ok<AGROW>
    labels{end+1} = sprintf('mount %d stroke',m); %#ok<AGROW>
end
for k = 1:numel(c.modeHz)                      % worst phasing for each in-band mode
    if c.modeHz(k) < band(1) || c.modeHz(k) > band(2), continue, end
    w = 2*pi*c.modeHz(k);
    proj = c.modeShapes(:,k).'*c.M*(hq(c,w) - c.G);
    U(:,end+1) = a.*exp(-1i*angle(proj(:))); %#ok<AGROW>
    freqs(end+1) = c.modeHz(k); %#ok<AGROW>
    labels{end+1} = sprintf('mode %d',k); %#ok<AGROW>
end
nd = size(U,2);
pose = zeros(nd*nPh,6);
base = zeros(nd*nPh,6);
for j = 1:nd
    H = hq(c,2*pi*freqs(j));
    rows = (j-1)*nPh + (1:nPh);
    pose(rows,:) = real(H*U(:,j)*exp(1i*ph)).';
    base(rows,:) = real(U(:,j)*exp(1i*ph)).';
end
d = struct('freqHz',freqs,'label',{labels},'input',U,'pose',pose,'base',base, ...
    'strokeBound',strokeBound,'strokeBoundHz',f(best),'gap',[]);
end

function a = syntheticAmplitude()
% Synthetic chassis motion amplitudes: 0.5 mm per translation, 0.1 deg per rotation.
% PLACEHOLDER until the measured input is supplied.
a = [0.5e-3; 0.5e-3; 0.5e-3; deg2rad([0.10; 0.10; 0.10])];
end

function s = springCheck(c,in)
% Realisability of the coil at each mount: it must not go solid (peak compression
% from free plus reserve within free - solid length) and must not buckle at its
% peak compression (Shigley eq 10-10/10-11, steel constants by default).
sp = in.spring;
s = struct('checked',false,'ok',true,'solidMargin',nan(4,1),'bucklingLimit',NaN, ...
    'peakCompressionRatio',nan(4,1),'note','');
if isempty(sp.freeLength) || isempty(sp.solidLength)
    s.note = 'spring.freeLength / solidLength not set: coil fit and buckling not checked';
    return
end
s.checked = true;
L0 = sp.freeLength(:).*ones(4,1);
Ls = sp.solidLength(:).*ones(4,1);
s.solidMargin = (L0 - Ls) - (c.peakCompressionFromFree + in.springReserve);
s.peakCompressionRatio = c.peakCompressionFromFree./L0;
ok = all(s.solidMargin >= 0);
if ~isempty(sp.meanDiameter)
    lam = sp.endAlpha*L0./sp.meanDiameter(:);            % effective slenderness
    C1 = sp.E/(2*(sp.E - sp.G));
    C2 = 2*pi^2*(sp.E - sp.G)/(2*sp.G + sp.E);
    limit = inf(4,1);
    unstable = lam.^2 > C2;
    limit(unstable) = C1*(1 - sqrt(1 - C2./lam(unstable).^2));
    s.bucklingLimit = limit;
    ok = ok && all(s.peakCompressionRatio < limit);
else
    s.note = 'spring.meanDiameter not set: buckling not checked';
end
s.ok = ok;
end

function c = skippedResponse(c,mounts,in,why)
% Unstable linearisation: integrating it only grows without bound (and used to
% stall the mesh clearance). Fail the time-domain gates without integrating.
c.time = 0; c.pose = zeros(1,6); c.baseMotion = zeros(1,6);
c.pinLength = c.equilibrium.length.';
c.staticCompression = mounts.zeroForcePinLength - c.equilibrium.length;
c.compressionStroke = inf(4,1); c.reboundStroke = inf(4,1);
c.peakCompressionFromFree = inf(4,1); c.maxRelRotationDeg = inf;
c.firstUnseatedTime = 0;
c.clearanceMethod = why;
c.meshSkipped = false;
c.staticGapLowerBound = -inf; c.sampledGapLowerBound = -inf;
c.screenStaticGap = -inf; c.screenSampledGap = -inf;
c.limitingPart = 1; c.limitingPartID = 1;
c.springCheck = springCheck(c,in);
c.gates = struct('isolation',c.isolationOK,'stableModes',false,'seated',false, ...
    'clearance',false,'rotation',false,'travel',false,'spring',false);
if mounts.el.nContact > 0, c.gates.contact = false; end
c.pass = false;
end

function a = clearanceAllowance(in,cad)
% Length taken off every measured gap before the clearance gate: fabrication and
% assembly tolerance, structural deflection, differential thermal growth, and for
% the mesh check the chord error of both tessellations (a faceted convex surface
% lies inside the true one, so each side can be up to its tolerance closer).
A = in.clearanceAllowance;
a = A.fabrication + A.deflection + abs(A.alpha*A.deltaT*A.length);
if strcmpi(in.clearanceMethod,'mesh') && isfield(cad,'meshTolerance')
    a = a + 2*cad.meshTolerance;
end
end

%% ===================== nonlinear elements (stops, contacts) =====================
function nl = nonlinearModel(c,eq,el,mounts)
% Linear part = mounts + extra springs + geometric terms of every element
% (all at the loaded equilibrium). Stops and contacts are added nonlinearly
% about their equilibrium state, so the zero state is the equilibrium.
nl.M = c.M; nl.G = c.G;
nl.K = (eq.Klin + eq.Klin.')/2;
nl.C = eq.Clin + eq.Ceq;                        % hysteretic mounts as equivalent viscous
Kg = c.Kb - c.K*c.G;                            % gravity tilt term
nl.Kb = nl.K*c.G + Kg;
nl.Cb = nl.C*c.G;
nl.el = el;
s = eq.el;
nl.stopB = s.stopB; nl.stopU0 = s.stopU; nl.stopF0 = s.stopForce;
nl.conB = s.conB; nl.conU0 = s.conU; nl.conN0eq = s.conNormal; nl.conFt0 = s.conTangential;
nl.z0 = zeros(2*el.nContact,1);
if el.stick
    for j = 1:el.nContact
        T = squeeze(el.conT(j,:,:));
        nl.z0(2*j-1:2*j) = T.'*s.conU(:,j);
    end
end
nl.Feq = zeros(6,1);
for i = 1:el.nStop
    nl.Feq = nl.Feq + s.stopB(:,:,i).'*(-s.stopForce(i)*el.stopDir(i,:).');
end
for j = 1:el.nContact
    nl.Feq = nl.Feq + s.conB(:,:,j).'*(s.conNormal(j)*el.conN(j,:).' + s.conTangential(:,j));
end
end

function dy = nonlinearRhs(t,y,motion,nl)
m = motion(t);
q = y(1:6); v = y(7:12);
qr = q - nl.G*m(:,1);
vr = v - nl.G*m(:,2);
F = nl.Kb*m(:,1) + nl.Cb*m(:,2) - nl.C*v - nl.K*q - nl.Feq;
[Fe,dz] = elementForces(qr,vr,y(13:end),nl);
dy = [v; nl.M\(F + Fe); dz];
end

function [F,dz,info] = elementForces(qr,vr,z,nl)
% Generalised force of the stops and contacts at relative pose qr / rate vr.
el = nl.el;
F = zeros(6,1);
dz = zeros(2*el.nContact,1);
info.stopForce = zeros(el.nStop,1);
info.conNormal = zeros(el.nContact,1);
info.conTangential = zeros(el.nContact,1);
for i = 1:el.nStop
    B = nl.stopB(:,:,i); e = el.stopDir(i,:).';
    pen = e.'*(nl.stopU0(:,i) + B*qr) - el.stopGap(i);
    if pen > 0
        f = max(0,el.stopK(i)*pen + el.stopC(i)*(e.'*(B*vr)));
        F = F + B.'*(-f*e);
        info.stopForce(i) = f;
    end
end
for j = 1:el.nContact
    B = nl.conB(:,:,j); n = el.conN(j,:).'; T = squeeze(el.conT(j,:,:));
    u = nl.conU0(:,j) + B*qr; ud = B*vr;
    delta = n.'*u;                              % separation along the normal from the datum
    N = el.conN0(j) - el.conKn(j)*delta;
    if N > 0, N = max(0,N - el.conCn(j)*(n.'*ud)); end
    zj = z(2*j-1:2*j);
    if N > 0 && el.conMu(j) > 0
        vt = T.'*ud;
        zmax = el.conMu(j)*N/el.conKt(j);
        dz(2*j-1:2*j) = vt - norm(vt)/zmax*zj;  % Dahl: presliding spring kt, saturates at mu N
        Ft = -el.conKt(j)*(T*zj);
    else
        dz(2*j-1:2*j) = -zj/1e-3;               % unloaded: no friction memory
        Ft = zeros(3,1);
    end
    F = F + B.'*(N*n + Ft);
    info.conNormal(j) = N;
    info.conTangential(j) = norm(Ft);
end
end

function h = elementHistory(time,state,motion,nl)
el = nl.el;
nt = numel(time);
h.stopForce = zeros(nt,el.nStop);
h.conNormal = zeros(nt,el.nContact);
h.conTangential = zeros(nt,el.nContact);
for k = 1:nt
    m = motion(time(k));
    qr = state(k,1:6).' - nl.G*m(:,1);
    vr = state(k,7:12).' - nl.G*m(:,2);
    [~,~,info] = elementForces(qr,vr,state(k,13:end).',nl);
    h.stopForce(k,:) = info.stopForce.';
    h.conNormal(k,:) = info.conNormal.';
    h.conTangential(k,:) = info.conTangential.';
end
h.stopMaxForce = max([h.stopForce; zeros(1,el.nStop)],[],1);
h.conMinNormal = min([h.conNormal; inf(1,el.nContact)],[],1);
h.conMaxTangential = max([h.conTangential; zeros(1,el.nContact)],[],1);
liftOff = find(any(h.conNormal <= 0,2),1);
h.firstLiftOffTime = NaN;
if ~isempty(liftOff), h.firstLiftOffTime = time(liftOff); end
end

function out = sineDwell(c,geo,mounts,in)
% Steady sinusoidal chassis acceleration of amplitude A along one axis; the lid
% sensor acceleration at the drive frequency divided by A. With friction or
% stops this depends on A, which the frequency-domain T cannot show.
sd = in.sineDwell;
f = sd.freqHz(:).'; A = sd.accel(:).'; ax = sd.axes(:).';
out.freqHz = f; out.accel = A; out.axes = ax;
out.T = nan(numel(f),numel(A),numel(ax));
if ~c.stableModes, return, end
el = mounts.el;
eq = c.equilibrium;
if el.nonlinear
    nl = nonlinearModel(c,eq,el,mounts);
else
    Ct = c.C + c.Ceq;
    nl = struct('M',c.M,'G',c.G,'K',c.K,'C',Ct,'Kb',c.Kb,'Cb',Ct*c.G,'el',el, ...
        'Feq',zeros(6,1),'z0',zeros(0,1));
end
S = pointJacobian(c.rotation*(geo.sensor-geo.cg));
cycles = getfieldOr(sd,'cycles',60); keep = getfieldOr(sd,'keepCycles',10);
for a = 1:numel(ax)
    for i = 1:numel(f)
        w = 2*pi*f(i);
        tEnd = cycles/f(i);
        tRamp = 0.25*tEnd;
        for k = 1:numel(A)
            mot = @(t) dwellMotion(t,ax(a),A(k),w,tRamp);
            ts = linspace(tEnd - keep/f(i),tEnd,40*keep+1);
            opts = odeset('RelTol',1e-7,'AbsTol',1e-10,'MaxStep',1/(40*f(i)));
            [~,y] = ode45(@(t,y) nonlinearRhs(t,y,mot,nl),[0 ts],[zeros(12,1); nl.z0],opts);
            y = y(2:end,:);
            acc = zeros(numel(ts),3);
            for r = 1:numel(ts)
                dy = nonlinearRhs(ts(r),y(r,:).',mot,nl);
                acc(r,:) = (S*dy(7:12)).';
            end
            % Norm of the three fundamental amplitudes, matching Taxis.
            use = 1:numel(ts)-1;
            amp = 2*abs(exp(-1i*w*ts(use).').'*acc(use,:))/numel(use);
            out.T(i,k,a) = norm(amp)/A(k);
        end
    end
end
end

function m = dwellMotion(t,axis,A,w,tRamp)
% Base translation along one axis with acceleration amplitude A, eased in over tRamp.
s = min(1,t/tRamp); env = s^2*(3-2*s);
denv = 0; if t < tRamp, denv = 6*s*(1-s)/tRamp; end
x = -A/w^2*sin(w*t); xd = -A/w*cos(w*t);
m = zeros(6,2);
m(axis,1) = env*x;
m(axis,2) = env*xd + denv*x;
end

%% ===================== slope (static tilt) =====================
function c = slopeCheck(c,geo,mounts,in,cad,j)
% Chassis tilted by [roll pitch] (deg): gravity in the chassis frame changes
% direction, the box sways on its mounts until the stops (if any) take over.
S = in.slopes;
g = in.gravity(j);
out = struct('rollDeg',{},'pitchDeg',{},'cgShift',{},'rotationDeg',{},'gap',{},'seated',{}, ...
    'stopForce',{},'conNormal',{},'meshSkipped',{},'ok',{},'error',{});
ok = true;
for k = 1:size(S,1)
    r = deg2rad(S(k,1)); p = deg2rad(S(k,2));
    Rs = [1 0 0; 0 cos(r) -sin(r); 0 sin(r) cos(r)]*[cos(p) 0 sin(p); 0 1 0; -sin(p) 0 cos(p)];
    fg = geo.mass*(Rs.'*[0;0;-g]);
    o = struct('rollDeg',S(k,1),'pitchDeg',S(k,2),'cgShift',nan(3,1),'rotationDeg',NaN,'gap',NaN, ...
        'seated',false,'stopForce',[],'conNormal',[],'meshSkipped',false,'ok',false,'error','');
    try
        [pk,Rk,eqk] = loadedEquilibrium(geo.cg,mounts,fg);
        o.cgShift = pk - c.cg;
        o.rotationDeg = rad2deg(norm(rotationVector(Rk*c.rotation.')));
        o.seated = all(eqk.length < mounts.zeroForcePinLength);
        o.stopForce = eqk.el.stopForce;
        o.conNormal = eqk.el.conNormal;
        T = Rk; t = pk - Rk*geo.cg;
        gp = struct('skipped',true);
        if strcmpi(in.clearanceMethod,'mesh')
            % Same cost guard as the time response: a large sway makes the pair
            % search very slow, so fall back to the conservative screen bound.
            gp = meshClearance(cad,T,t,struct('maxTravel',in.meshTravelCap));
            o.gap = gp.static;
        end
        if gp.skipped
            [o.gap,~,~] = clearanceScreen(cad,geo.cg,pk,Rk,zeros(1,6),zeros(1,6),1);
            o.meshSkipped = strcmpi(in.clearanceMethod,'mesh');
        end
        availableGap = o.gap - c.clearanceAllowance;
        o.ok = o.seated && availableGap > 0 && availableGap >= in.slopeMinGap && ...
            (isempty(o.conNormal) || all(o.conNormal > 0));
    catch err
        o.error = err.message;
    end
    ok = ok && o.ok;
    out(end+1) = o; %#ok<AGROW>
end
c.slope = out;
c.gates.slope = ok;
c.pass = all(cell2mat(struct2cell(c.gates)));
end

function v = rotationVector(R)
a = acos(max(-1,min(1,(trace(R)-1)/2)));
if a < 1e-9, v = zeros(3,1); return, end
v = a/(2*sin(a))*[R(3,2)-R(2,3); R(1,3)-R(3,1); R(2,1)-R(1,2)];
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
for iter = 1:60
    eq = mountState(p,R,mounts,fg);
    residual = norm(scale.*eq.residual);
    if residual < 1e-7
        return
    end
    if rcond(eq.K) < 1e-12
        error('Cannot solve gravity equilibrium with singular mount stiffness. Check the restraints.');
    end
    dq = eq.K\eq.residual;
    for factor = 2.^-(0:12)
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
s.C = zeros(6);                                 % viscous damping used in the frequency domain
s.D = zeros(6);                                 % hysteretic damping (imaginary stiffness)
s.Ceq = zeros(6);                               % viscous stand-in for D in the time domain
eta = zeros(4,1);
if isfield(m,'lossFactor'), eta = m.lossFactor; end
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
    if eta(i) > 0
        % Hysteretic mount: loss in phase with velocity, proportional to the elastic
        % rates of the coil and guide (not the geometric -F/L term).
        s.D = s.D + eta(i)*(B.'*(seated*m.axialK(i)*axial + m.shearK(i)*guidePlane)*B);
        s.Ceq = s.Ceq + B.'*ct*B;
    else
        s.C = s.C + B.'*ct*B;
    end
    s.length(i) = L;
    s.axes(i,:) = n.';
    s.gaps(i,:) = dr.';
    s.force(i,:) = F.';
    s.axialForce(i) = Fa;
    s.lengthGradient(i,:) = n.'*B;
    s.axialRows(i,:) = sqrt(seated*m.axialK(i))*s.lengthGradient(i,:);
end
s.Klin = s.K; s.Clin = s.C;
s.el = struct('extraForce',zeros(3,0),'stopU',zeros(3,0),'stopB',zeros(3,6,0),'stopForce',zeros(0,1), ...
    'stopPen',zeros(0,1),'conU',zeros(3,0),'conB',zeros(3,6,0),'conNormal',zeros(0,1),'conTangential',zeros(3,0));
if ~isfield(m,'el'), return, end
el = m.el;
cg0 = m.cg0;
% Extra linear springs (leaves, inboard coils): force F0 at the datum, rate K.
s.el.extraForce = zeros(3,el.nExtra);
for j = 1:el.nExtra
    r0 = el.extraPos(j,:).' - cg0;
    r = R*r0;
    u = p + r - cg0 - r0;
    Kd = diag(el.extraK(j,:)); Cd = diag(el.extraC(j,:));
    F = el.extraF0(j,:).' - Kd*u;
    B = pointJacobian(r);
    s.residual = s.residual + B.'*F;
    s.K = s.K + B.'*Kd*B;
    s.K(4:6,4:6) = s.K(4:6,4:6) + dot(r,F)*eye(3) - r*F.';
    s.C = s.C + B.'*Cd*B;
    s.el.extraForce(:,j) = F;
end
s.Klin = s.K; s.Clin = s.C;
% Stops: one-sided springs that engage after their gap (no static damping).
s.el.stopU = zeros(3,el.nStop); s.el.stopB = zeros(3,6,el.nStop);
s.el.stopForce = zeros(el.nStop,1); s.el.stopPen = zeros(el.nStop,1);
for i = 1:el.nStop
    r0 = el.stopPos(i,:).' - cg0;
    r = R*r0;
    u = p + r - cg0 - r0;
    e = el.stopDir(i,:).';
    pen = e.'*u - el.stopGap(i);
    f = el.stopK(i)*max(0,pen);
    F = -f*e;
    B = pointJacobian(r);
    s.residual = s.residual + B.'*F;
    kGeo = dot(r,F)*eye(3) - r*F.';
    s.K(4:6,4:6) = s.K(4:6,4:6) + kGeo;
    s.Klin(4:6,4:6) = s.Klin(4:6,4:6) + kGeo;
    if pen > 0
        s.K = s.K + el.stopK(i)*(B.'*(e*e.')*B);
        s.C = s.C + el.stopC(i)*(B.'*(e*e.')*B);
    end
    s.el.stopU(:,i) = u; s.el.stopB(:,:,i) = B; s.el.stopForce(i) = f; s.el.stopPen(i) = pen;
end
% Contacts: unilateral normal spring with preload; tangential stick or slip.
s.el.conU = zeros(3,el.nContact); s.el.conB = zeros(3,6,el.nContact);
s.el.conNormal = zeros(el.nContact,1); s.el.conTangential = zeros(3,el.nContact);
for j = 1:el.nContact
    r0 = el.conPos(j,:).' - cg0;
    r = R*r0;
    u = p + r - cg0 - r0;
    n = el.conN(j,:).';
    N = max(0,el.conN0(j) - el.conKn(j)*(n.'*u));
    Pt = eye(3) - n*n.';
    Ft = zeros(3,1);
    if el.stick && N > 0, Ft = -el.conKt(j)*Pt*u; end
    F = N*n + Ft;
    B = pointJacobian(r);
    s.residual = s.residual + B.'*F;
    kGeo = dot(r,F)*eye(3) - r*F.';
    s.K(4:6,4:6) = s.K(4:6,4:6) + kGeo;
    s.Klin(4:6,4:6) = s.Klin(4:6,4:6) + kGeo;
    if N > 0
        Kc = el.conKn(j)*(n*n.');
        Cc = el.conCn(j)*(n*n.');
        if el.stick, Kc = Kc + el.conKt(j)*Pt; end
        s.K = s.K + B.'*Kc*B;
        s.C = s.C + B.'*Cc*B;
    end
    s.el.conU(:,j) = u; s.el.conB(:,:,j) = B; s.el.conNormal(j) = N; s.el.conTangential(:,j) = Ft;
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
% Synthetic six-axis linear chirp, distinct phases per channel. Flat envelope with
% 10% raised-cosine tapers at each end, so every frequency in the band is driven at
% full amplitude (a sin^2 envelope over the whole sweep left the 5 Hz isolator
% modes at about 0.2 of it). A sweep this fast still cannot build a lightly damped
% resonance up to steady state, which is why steadyDwell adds resonance dwells.
a = syntheticAmplitude();
phase = 2*pi*(f(1)*t + diff(f)*t^2/(2*T)) + (0:5).'*pi/3;
phaseRate = 2*pi*(f(1) + diff(f)*t/T);
Tt = 0.1*T;
if t < Tt
    env = (1 - cos(pi*t/Tt))/2; envRate = pi/(2*Tt)*sin(pi*t/Tt);
elseif t > T - Tt
    env = (1 - cos(pi*(T-t)/Tt))/2; envRate = -pi/(2*Tt)*sin(pi*(T-t)/Tt);
else
    env = 1; envRate = 0;
end
motion = [a.*env.*sin(phase), a.*(envRate.*sin(phase) + env*phaseRate.*cos(phase))];
end

function F = mountInput(motion,Kb,Cb)
F = Kb*motion(:,1) + Cb*motion(:,2);
end

function say(in,msg)
% Progress hook: in.progressFcn(msg), e.g. @(s) fprintf('%s\n',s) or a logger.
if ~isempty(in.progressFcn)
    in.progressFcn(sprintf('[%s] %s',datestr(now,'HH:MM:SS'),msg));
end
end

function out = ternary(cond,a,b)
out = b;
if cond, out = a; end
end

function a = mergeStruct(a,b)
f = fieldnames(b);
for k = 1:numel(f)
    if isstruct(b.(f{k})) && isfield(a,f{k}) && isstruct(a.(f{k})) && isscalar(b.(f{k})) && isscalar(a.(f{k}))
        a.(f{k}) = mergeStruct(a.(f{k}),b.(f{k}));
    else
        a.(f{k}) = b.(f{k});
    end
end
end
