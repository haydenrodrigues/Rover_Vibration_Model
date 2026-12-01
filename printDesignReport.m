function printDesignReport(d)
% Console report for a computeDesign result (also captured by the GUI via evalc).
in = d.inputs;
axisNames = {'all','x','y','z','rx','ry','rz'};
fprintf('\n===== 7A isolator design =====\n');
src = d.cad.source;
if isfield(src,'model') && ~isempty(src.model)
    fprintf('CAD model: %s\n',src.model);
end
if isfield(src,'history')
    h = src.history;
    fprintf('Fusion history: %s v%d (%s)\n',h.document,h.number,h.source);
end
if strcmp(src.type,'fusion')
    fprintf('Geometry: Fusion export "%s" v%d, exported %s (%d moving parts)\n',src.document,src.version, ...
        src.exportedAt,numel(d.cad.partVolume));
    if src.isModified
        fprintf('  export includes unsaved edits based on v%d\n',src.version);
    end
    if ~isempty(src.attachedAssemblies)
        fprintf('  rigidly joined to the box: %s\n',strjoin(src.attachedAssemblies,', '));
    end
else
    fprintf('Geometry: snapshot %s\n',src.file);
end
fprintf('Moving mass %.4f kg; CG [x y z] (mm): %.2f %.2f %.2f\n',d.mass,1000*d.referenceCG);
fprintf('Density: default %.0f kg/m^3, gasket %.0f',in.density.default,in.density.gasket);
for i = 1:2:numel(in.density.groups)
    fprintf(', %s %.0f',in.density.groups{i},in.density.groups{i+1});
end
fprintf('\nInertia about CG (kg m^2):\n'); disp(d.referenceInertiaCG);
for i = 1:numel(d.provisional), fprintf('PROVISIONAL: %s\n',d.provisional{i}); end

fprintf('\n-- Excitation spec -> natural-frequency ceilings (zeta = %.2f) --\n',d.spec.zeta);
fprintf('  f_exc (Hz)  T target  axis    r = f/fn   ceiling fn (Hz)\n');
for i = 1:numel(d.spec.f)
    tag = ''; if i == d.spec.binding, tag = '  <- binds'; end
    fprintf('  %8.2f    %6.2f    %-4s   %6.3f     %8.2f%s\n',d.spec.f(i),d.spec.T(i), ...
        axisNames{d.spec.axis(i)+1},d.spec.r(i),d.spec.ceiling(i),tag);
end
fprintf('Governing design fn per axis (x %.2f margin) [x y z rx ry rz] (Hz): %s\n', ...
    d.spec.margin,num2str(d.spec.governingHz,'%7.2f'));
fprintf('Seed: k_tot = m(2 pi %.2f)^2 = %.1f N/m -> %.1f N/m per mount\n', ...
    d.seed.fTarget,d.seed.kTot,d.seed.axialK);

ds = d.dampingSearch;
if ~isempty(ds)
    fprintf('\n-- Damping ratio (SOLVED, a design output) --\n');
    fprintf('  zeta   ceiling (Hz)  axialK max  shear/axial  worst gap (mm)  max stroke (mm)  axialK min  gates\n');
    for i = 1:numel(ds.zetaGrid)
        tag = ''; if i == ds.best, tag = '  <- chosen'; end
        fprintf('  %4.2f     %6.2f      %7.1f      %5.3f        %6.2f          %5.2f         %7.1f    %s%s\n', ...
            ds.zetaGrid(i),ds.ceilingHz(i),ds.axialKMax(i),ds.ratio(i),1000*ds.minGap(i), ...
            1000*ds.maxStroke(i),ds.axialKMin(i),checkText(ds.gatesPass(i)),tag);
    end
    fprintf('Chosen zeta = %.2f: %s.\n',d.damping.zeta,ds.rule);
    if ds.onEdge, fprintf('Chosen zeta is at the edge of zetaGrid; widen the grid.\n'); end
    fprintf('Damper per mount: axial c = %.2f N s/m, shear c = %.2f N s/m (reference: 9A spring + PE foam measured zeta 0.213).\n', ...
        d.damping.axialC(1),d.damping.shearC(1));
end

fprintf('\n-- Stiffness (%s) --\n',ternary(in.solveStiffness,'SOLVED, the design output','given, forward analysis'));
if in.solveStiffness
    fprintf('Criterion: %s. Shear/axial ratio %.3f chosen to maximise the lowest mode.\n', ...
        in.isolationCriterion,d.stiffness.ratio);
    if d.search.capped, fprintf('Search hit its upper stiffness limit; widen the grid.\n'); end
end
fprintf(' Mount  axialK (N/m)  shearK (N/m)  axialC (N s/m)  shearC (N s/m)  preload (N)  zero-force pin (mm)\n');
for k = 1:4
    fprintf('  %d      %8.1f      %8.1f       %7.2f         %7.2f       %6.2f        %7.2f\n',k, ...
        d.stiffness.axialK(k),d.stiffness.shearK(k),d.stiffness.axialC(k),d.stiffness.shearC(k), ...
        d.stiffness.preloadForce(k),1000*d.stiffness.zeroForcePinLength(k));
end

for c = d.cases
    fprintf('\n-- %s (g = %.2f) --\n',c.caseName,c.gravity);
    fprintf('CG change from CAD datum [x y z] (mm): %+.2f %+.2f %+.2f\n',1000*(c.cg-d.referenceCG));
    fprintf(' Mode  fn (Hz)  limit (Hz)  damping (%%)  vertical mass (%%)\n');
    for k = 1:6
        fprintf('  %d    %6.2f    %6.2f      %6.2f        %6.2f   %s\n',k,c.modeHz(k), ...
            c.modeLimitHz(k),100*c.modalDamping(k),100*c.verticalMassFraction(k), ...
            checkText(c.modeHz(k) <= c.modeLimitHz(k)));
    end
    fprintf('Transmissibility at the lid sensor\n   Hz    Tx     Ty     Tz    worst  checked(axis)  target\n');
    for k = 1:numel(c.checkHz)
        fprintf('  %4.1f  %5.3f  %5.3f  %5.3f  %5.3f   %5.3f (%-3s)    %.2f  %s\n',c.checkHz(k), ...
            c.Taxis(k,:),c.Tworst(k),c.T(k),axisNames{c.checkAxis(k)+1},c.Ttarget(k),checkText(c.Tok(k)));
    end
    if ~isempty(c.Trot)
        fprintf('Rotational transmissibility (body rotation per chassis rotation)\n   Hz    roll   pitch  yaw\n');
        for k = 1:numel(c.checkHz)
            fprintf('  %4.1f  %5.3f  %5.3f  %5.3f\n',c.checkHz(k),c.Trot(k,:));
        end
    end
    printElements(d,c);
    fprintf(' Mount  axial force (N)  static comp / dyn comp / rebound (mm)\n');
    for k = 1:4
        fprintf('  %d       %6.2f          %6.2f / %5.2f / %5.2f\n',k,c.equilibrium.axialForce(k), ...
            1000*[c.staticCompression(k),c.compressionStroke(k),c.reboundStroke(k)]);
    end
    if strcmp(c.clearanceMethod,'mesh')
        w = c.gapWitness;
        fprintf(['Clearance (posed CAD meshes) static / minimum: %.2f / %.2f mm at t = %.2f s, ' ...
            'limiting %s #%d at [%.1f %.1f %.1f] mm, closing along [%.2f %.2f %.2f].\n'], ...
            1000*c.staticGapLowerBound,1000*c.sampledGapLowerBound,c.gapTimeOfMinimum, ...
            d.cad.partName{c.limitingPart},c.limitingPartID,1000*w.movingPointDatum,w.direction);
        fprintf('  (old norm screen, for reference: %.2f / %.2f mm.) Max relative rotation %.2f deg.\n', ...
            1000*c.screenStaticGap,1000*c.screenSampledGap,c.maxRelRotationDeg);
    else
        fprintf('Clearance [%s] static / sampled: %.2f / %.2f mm (limiting %s #%d). Max relative rotation %.2f deg.\n', ...
            c.clearanceMethod,1000*c.staticGapLowerBound,1000*c.sampledGapLowerBound,d.cad.partName{c.limitingPart}, ...
            c.limitingPartID,c.maxRelRotationDeg);
    end
    if ~isempty(c.clearanceAllowance) && c.clearanceAllowance > 0
        fprintf('Clearance allowance %.2f mm (fabrication + deflection + thermal) taken off: effective minimum %.2f mm vs %.2f required.\n', ...
            1000*c.clearanceAllowance,1000*(c.sampledGapLowerBound-c.clearanceAllowance),1000*in.minGap);
    end
    if isfinite(c.firstUnseatedTime)
        fprintf('Spring unseats at %.3f s; later linear response is invalid.\n',c.firstUnseatedTime);
    end
    printSlopes(c,in);
    printDwell(c);
    printGates(c.gates);
end

fprintf('\n-- Feasibility window --\n');
w = d.window;
if isempty(w)
    fprintf('Not computed (forward mode or findWindow = false).\n');
elseif w.empty
    fprintf('EMPTY: the stiffest design that meets isolation already fails: %s\n',strjoin(w.failedAtCeiling,', '));
    fprintf('Options: buy travel/clearance, move the preload datum (preloadGravity), change the mount layout, or assign excitation axes.\n');
else
    fprintf('axialK %.1f .. %.1f N/m (shearK %.1f .. %.1f) at ratio %.3f\n',w.axialK,w.shearK,w.ratio);
    fprintf('Highest mode %.2f .. %.2f Hz; bounce mode %.2f .. %.2f Hz. Soft end set by %s.\n', ...
        w.topModeHz,w.bounceHz,w.softLimit);
    fprintf('Isolation ceiling %.2f Hz (design %.2f Hz with margin).\n',w.ceilingHz,w.designCeilingHz);
end

s = d.spring;
fprintf('\n-- Spring requirements (stiffness above) --\n');
fprintf('Peak static compression %.2f mm; dynamic compression %.2f mm; rebound %.2f mm.\n', ...
    1000*[s.maxStaticCompression,s.peakStroke,s.peakRebound]);
fprintf('Min loaded coil = solid + %.2f mm; min free coil = solid + %.2f mm (%.1f mm reserve).\n', ...
    1000*[s.minLoadedCoilAboveSolid,s.minFreeCoilAboveSolid,in.springReserve]);
if s.unseated, fprintf('A case unseats: stroke extrema are extrapolations.\n'); end

fprintf('\n===== VERDICT: %s =====\n',checkText(d.pass));
printGates(d.gates);
end

function printElements(d,c)
if ~isfield(d,'elements') || isempty(d.elements), return, end
el = d.elements;
if el.nExtra + el.nStop + el.nContact == 0, return, end
s = c.elementStatic;
for j = 1:el.nExtra
    fprintf('Extra spring %d at [%.1f %.1f %.1f] mm: k [%.0f %.0f %.0f] N/m, static force on box [%.2f %.2f %.2f] N\n', ...
        j,1000*el.extraPos(j,:),el.extraK(j,:),s.extraForce(:,j));
end
r = c.elementResponse;
for i = 1:el.nStop
    dyn = NaN; if ~isempty(r), dyn = r.stopMaxForce(i); end
    fprintf('Stop "%s": gap %.2f mm, k %.0f N/m; static penetration %.2f mm, static force %.2f N, peak force %.2f N\n', ...
        el.stopName{i},1000*el.stopGap(i),el.stopK(i),1000*max(0,s.stopPen(i)),s.stopForce(i),dyn);
end
for j = 1:el.nContact
    nmin = NaN; tmax = NaN; if ~isempty(r), nmin = r.conMinNormal(j); tmax = r.conMaxTangential(j); end
    fprintf('Contact "%s": preload at datum %.2f N, static normal %.2f N, min normal %.2f N, peak friction %.2f N (mu %.3f)%s\n', ...
        el.conName{j},el.conN0(j),s.conNormal(j),nmin,tmax,el.conMu(j),ternary(nmin <= 0,'  LIFTS OFF',''));
end
end

function printSlopes(c,in)
if isempty(c.slope), return, end
fprintf('Static slopes (chassis tilted; box sways on its mounts and stops):\n  roll  pitch  sway x/y/z (mm)        rot (deg)  gap (mm)  stop forces (N)  verdict\n');
for s = c.slope
    if ~isempty(s.error)
        fprintf('  %4.0f  %5.0f  equilibrium failed: %s\n',s.rollDeg,s.pitchDeg,s.error); continue
    end
    fprintf('  %4.0f  %5.0f  %6.2f %6.2f %6.2f    %6.2f    %6.2f    %-15s  %s\n',s.rollDeg,s.pitchDeg, ...
        1000*s.cgShift,s.rotationDeg,1000*s.gap,mat2str(round(s.stopForce(:).',1)),checkText(s.ok));
end
fprintf('  (gate: seated, gap minus allowance positive and >= %.2f mm, no contact lift-off)\n',1000*in.slopeMinGap);
end

function printDwell(c)
sd = c.sineDwell;
if isempty(sd), return, end
ax = 'xyz';
fprintf('Sine dwell (nonlinear; lid acceleration / chassis acceleration at the drive frequency):\n');
for a = 1:numel(sd.axes)
    fprintf('  input along %s   A (m/s^2): %s\n',ax(sd.axes(a)),sprintf('%8.3f',sd.accel));
    for i = 1:numel(sd.freqHz)
        fprintf('    %5.1f Hz           T: %s\n',sd.freqHz(i),sprintf('%8.3f',sd.T(i,:,a)));
    end
end
end

function printGates(g)
f = fieldnames(g);
fprintf('Gates:');
for k = 1:numel(f), fprintf(' %s %s |',f{k},checkText(g.(f{k}))); end
fprintf('\n');
end

function label = checkText(ok)
label = 'FAIL';
if ok, label = 'PASS'; end
end

function out = ternary(cond,a,b)
out = b;
if cond, out = a; end
end
