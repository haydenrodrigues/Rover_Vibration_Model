function gap = meshClearance(cad,T,t,opts)
% Directional clearance between the posed moving CAD mesh and the fixed CAD mesh.
%   gap = meshClearance(cad,T,t)
%   gap = meshClearance(cad,T,t,struct('maxTravel',0.015))
% opts.maxTravel (m, default Inf): if any moving hull corner travels further than
%       this from the CAD datum, return at once with gap.skipped = true (and
%       gap.travel). The pair search grows with travel (2 mm ~1 s, 24 mm ~30 s for
%       5 poses on the fork), so very large responses used to stall a solve for
%       hours or run out of memory building the pair list.
% cad   geometry from loadCadGeometry (shellVertices/Faces = moving, baseVertices/Faces = fixed)
% T,t   rigid poses of the moving body in the chassis frame, x' = T(:,:,k)*x + t(:,k)
%       (3x3xK and 3xK). Pose 1 must be the static equilibrium.
%
% Returns the exact triangle-to-triangle surface separation at every pose, so the
% direction of motion counts: a part moving parallel to a nearby wall loses no gap.
% This replaces the norm screen (reference gap minus the largest displacement in
% any direction), which is a conservative lower bound.
%
%   gap.history       separation at each pose (m), zero where the surfaces cross
%   gap.static        separation at pose 1
%   gap.minimum       smallest separation over the poses, at pose gap.minIndex
%   gap.witness       closest pair at the minimum: movingTri / fixedTri (1-based mesh
%                     face indices), movingPoint / fixedPoint (posed, chassis frame),
%                     movingPointDatum (same material point at the CAD datum), direction
%   gap.staticWitness the same at pose 1
%   gap.part          moving part (index into cad.partName) holding the witness point
%
% The result is exact on the tessellated meshes at the given poses. It is unsigned:
% it reports zero where surfaces cross but not penetration depth, and it does not
% detect a part wholly inside another without crossing surfaces. Clearance between
% poses is not checked, so pass poses as densely as the motion requires.
%
% Speed: triangle pairs near each other at the CAD datum are found once per
% geometry and cached. Each call keeps only pairs whose distance at equilibrium,
% less how far their moving triangle travels, could still reach the minimum.

K = size(T,3);
assert(isequal(size(T,1:3),[3 3 K]) && isequal(size(t,1:2),[3 K]) && ismatrix(t) && K >= 1, ...
    'meshClearance needs T as 3x3xK and t as 3xK.');
assert(all(isfield(cad,{'shellVertices','shellFaces','baseVertices','baseFaces'})), ...
    'meshClearance needs the moving and fixed meshes in the geometry.');
Vm = double(cad.shellVertices);
Fm = double(cad.shellFaces);
Vf = double(cad.baseVertices);
Ff = double(cad.baseFaces);
distanceTol = 32*eps(max(1,max(abs([Vm; Vf]),[],'all')));

% Furthest any moving point travels from the CAD datum (the hull corners bound it).
corners = boxCorners(Vm);
moved = pagemtimes(T,corners.') + reshape(t,3,1,K) - corners.';
travel = max(vecnorm(moved,2,1),[],'all');
maxTravel = inf;
if nargin >= 4 && isfield(opts,'maxTravel') && ~isempty(opts.maxTravel), maxTravel = opts.maxTravel; end
gap.skipped = travel > maxTravel;
gap.travel = travel;
if gap.skipped
    [gap.history,gap.minimum,gap.minIndex,gap.static,gap.part,gap.pairsChecked] = deal(nan(K,1),NaN,1,NaN,1,0);
    gap.witness = []; gap.staticWitness = [];
    return
end

% Pairs with datum box gap >= cut are at least cut - travel apart at every pose, so
% the cached pair set is complete once cut >= (an upper bound on the minimum) + travel.
pairs = candidatePairs(Vm,Fm,Vf,Ff,[]);
while true
    static = closestOverPoses(Vm,Fm,Ff,Vf,pairs,(1:numel(pairs.moving)).',T(:,:,1),t(:,1),distanceTol);
    if isinf(static.distance)                    % nothing within cut: widen the search
        assert(pairs.cut < 1,'No fixed geometry within 1 m of the moving mesh.');
        pairs = candidatePairs(Vm,Fm,Vf,Ff,2*pairs.cut + travel);
        continue
    end
    needed = static.distance + travel;
    if pairs.cut >= needed, break, end
    pairs = candidatePairs(Vm,Fm,Vf,Ff,needed + 2e-3);
end
upper = static.distance;                         % the minimum over all poses is no larger

% Each moving triangle's largest travel from the equilibrium pose.
[tris,~,local] = unique(pairs.moving);
[verts,~,vlocal] = unique(Fm(tris,:));
vlocal = reshape(vlocal,[],3);
X0 = Vm(verts,:).';
P1 = T(:,:,1)*X0 + t(:,1);
reach = zeros(numel(verts),1);
chunk = max(1,floor(4e6/numel(verts)));
for k0 = 1:chunk:K
    ks = k0:min(K,k0+chunk-1);
    P = pagemtimes(T(:,:,ks),X0) + reshape(t(:,ks),3,1,[]);
    reach = max(reach,max(vecnorm(P - P1,2,1),[],3).');
end
triReach = max(reach(vlocal),[],2);

% Box gap at equilibrium is a lower bound on the pair distance there; a pair can
% only come closer than that by its moving triangle's travel.
eqGap = sqrt(pairGap2(posedTriBoxes(P1,vlocal),local,pairs.fixedLo,pairs.fixedHi,(1:numel(local)).'));
keep = find(eqGap - triReach(local) <= upper + distanceTol);
% Tighten with the exact distance at equilibrium, which closestOverPoses also uses
% per pose: a pair is at least its equilibrium distance less its triangle's travel.
eqDist = pairDistances(Vm,Fm,Vf,Ff,pairs,keep,T(:,:,1),t(:,1));
near = eqDist - triReach(local(keep)) <= upper + distanceTol;
keep = keep(near);
run = closestOverPoses(Vm,Fm,Ff,Vf,pairs,keep,T,t,distanceTol,eqDist(near));

gap.history = run.history;
[gap.minimum,gap.minIndex] = min(run.history);
gap.static = run.history(1);
gap.witness = witnessAt(run,gap.minIndex,T,t);
gap.staticWitness = witnessAt(run,1,T,t);
gap.part = partAt(cad,gap.witness.movingPointDatum);
gap.pairsChecked = numel(keep);
end

%% ===================== pair search =====================
function out = closestOverPoses(Vm,Fm,Ff,Vf,pairs,sel,T,t,distanceTol,refDist)
% Exact minimum separation over the selected cached pairs at each pose.
% refDist (optional): each pair's exact distance at pose 1. A pair is then at least
% refDist minus its moving triangle's travel from pose 1, a far tighter bound than
% the box gap for large CAD triangles.
K = size(T,3);
if nargin < 10, refDist = zeros(numel(sel),1); end
I = pairs.moving(sel);
J = pairs.fixed(sel);
[tris,~,local] = unique(I);
[verts,~,vlocal] = unique(Fm(tris,:));
vlocal = reshape(vlocal,[],3);
X0 = Vm(verts,:).';
nV = numel(verts);
fixedLo = pairs.fixedLo(:,sel);
fixedHi = pairs.fixedHi(:,sel);
B = cat(3,Vf(Ff(J,1),:),Vf(Ff(J,2),:),Vf(Ff(J,3),:));
P1 = T(:,:,1)*X0 + t(:,1);

out.history = inf(K,1);
out.pair = zeros(K,1);
out.movingPoint = nan(K,3);
out.fixedPoint = nan(K,3);
out.movingTri = I;
out.fixedTri = J;
out.distance = inf;
if isempty(sel), return, end
chunk = max(1,floor(2e6/max(numel(sel),nV)));
for k0 = 1:chunk:K
    ks = k0:min(K,k0+chunk-1);
    nk = numel(ks);
    P = pagemtimes(T(:,:,ks),X0) + reshape(t(:,ks),3,1,[]);     % 3 x nV x nk
    G = pairGap2(posedTriBoxes(P,vlocal),local,fixedLo,fixedHi,(1:numel(sel)).');  % pairs x nk
    move = reshape(vecnorm(P - P1,2,1),nV,nk);
    triMove = max(max(move(vlocal(:,1),:),move(vlocal(:,2),:)),move(vlocal(:,3),:));
    G = max(G,max(0,refDist(:) - triMove(local,:)).^2);   % squared lower bound per pair and pose
    % Upper bound per pose: exact distance of the pair with the smallest lower bound.
    [~,first] = min(G,[],1);
    d0 = exactAt(P,nV,vlocal,local,B,first(:),(1:nk).');
    % Retain ties within roundoff, including the pair that provided the upper bound.
    [pi_,ki] = find(G <= (d0(:).' + distanceTol).^2);
    [d,pa,pb] = exactAt(P,nV,vlocal,local,B,pi_,ki);
    [best,order] = sortrows([ki d],[1 2]);
    firstOfPose = [true; diff(best(:,1)) ~= 0];
    row = order(firstOfPose);
    kk = ks(ki(row));
    out.history(kk) = d(row);
    out.pair(kk) = pi_(row);
    out.movingPoint(kk,:) = pa(row,:);
    out.fixedPoint(kk,:) = pb(row,:);
end
out.distance = min(out.history);
end

function d = pairDistances(Vm,Fm,Vf,Ff,pairs,sel,T1,t1)
% Exact distance of each selected pair at one pose.
d = zeros(numel(sel),1);
step = 2e5;
for s0 = 1:step:numel(sel)
    s = sel(s0:min(end,s0+step-1));
    f = Fm(pairs.moving(s),:);
    A = cat(3,(T1*Vm(f(:,1),:).' + t1).',(T1*Vm(f(:,2),:).' + t1).',(T1*Vm(f(:,3),:).' + t1).');
    g = Ff(pairs.fixed(s),:);
    B = cat(3,Vf(g(:,1),:),Vf(g(:,2),:),Vf(g(:,3),:));
    d(s0:s0+numel(s)-1) = triangleDistance(A,B);
end
end

function [d,pa,pb] = exactAt(P,nV,vlocal,local,B,pairIdx,poseIdx)
% Exact triangle distances for (pair, pose-in-chunk) entries.
flat = reshape(P,3,[]);
base = (poseIdx(:)-1)*nV;
v = vlocal(local(pairIdx),:);
A = cat(3,flat(:,base+v(:,1)).',flat(:,base+v(:,2)).',flat(:,base+v(:,3)).');
[d,pa,pb] = triangleDistance(A,B(pairIdx,:,:));
end

function boxes = posedTriBoxes(P,vlocal)
% Axis-aligned boxes of posed triangles: lo/hi each 3 x nTri x nPose.
a = P(:,vlocal(:,1),:); b = P(:,vlocal(:,2),:); c = P(:,vlocal(:,3),:);
boxes.lo = min(min(a,b),c);
boxes.hi = max(max(a,b),c);
end

function g2 = pairGap2(boxes,local,fixedLo,fixedHi,sel)
% Squared gap between posed moving-triangle boxes and fixed-triangle boxes.
lo = boxes.lo(:,local(sel),:);
hi = boxes.hi(:,local(sel),:);
g = max(0,max(fixedLo(:,sel) - hi, lo - fixedHi(:,sel)));
g2 = reshape(sum(g.^2,1),numel(sel),[]);
end

function pairs = candidatePairs(Vm,Fm,Vf,Ff,cut)
% Moving/fixed triangle pairs whose datum boxes are within cut, cached per geometry.
persistent cache
key = [size(Vm,1) size(Fm,1) size(Vf,1) size(Ff,1) sum(Vm,'all') sum(Vf,'all')];
if isempty(cut)
    if ~isempty(cache) && isequal(cache.key,key), pairs = cache; return, end
    cut = 8e-3;
end
if ~isempty(cache) && isequal(cache.key,key) && cache.cut >= cut
    pairs = cache;
    return
end
[mLo,mHi] = triBoxes(Vm,Fm);
[fLo,fHi] = triBoxes(Vf,Ff);
% Coarse pass on a grid of cut-sized cells: keep moving triangles whose box grown
% by cut touches a cell that holds fixed geometry, and the fixed triangles there.
h = cut;
origin = min([mLo; fLo],[],1) - 2*cut;
[fixedCells,fixedOwner] = cellKeys(fLo,fHi,origin,h,0);
[movingCells,movingOwner] = cellKeys(mLo,mHi,origin,h,cut);
near = ismember(movingCells,fixedCells);
movingNear = unique(movingOwner(near));
fixedNear = unique(fixedOwner(ismember(fixedCells,movingCells(near))));
% Fine pass: box gap under cut.
lo = fLo(fixedNear,:); hi = fHi(fixedNear,:);
I = cell(numel(movingNear),1);
J = I;
for n = 1:numel(movingNear)
    i = movingNear(n);
    g = max(0,max(lo - mHi(i,:), mLo(i,:) - hi));
    hit = find(sum(g.^2,2) < cut^2);
    I{n} = repmat(i,numel(hit),1);
    J{n} = fixedNear(hit);
end
pairs.key = key;
pairs.cut = cut;
pairs.moving = vertcat(I{:},zeros(0,1));
pairs.fixed = vertcat(J{:},zeros(0,1));
pairs.fixedLo = fLo(pairs.fixed,:).';
pairs.fixedHi = fHi(pairs.fixed,:).';
cache = pairs;
end

function [lo,hi] = triBoxes(V,F)
a = V(F(:,1),:); b = V(F(:,2),:); c = V(F(:,3),:);
lo = min(min(a,b),c);
hi = max(max(a,b),c);
end

function [keys,owner] = cellKeys(lo,hi,origin,h,grow)
% Every grid cell each box (grown by grow) overlaps, as a numeric key.
a = floor((lo - grow - origin)/h);
b = floor((hi + grow - origin)/h);
count = b - a + 1;
n = prod(count,2);
owner = reshape(repelem((1:size(lo,1)).',n),[],1);  % column even for a single box
k = (0:sum(n)-1).' - reshape(repelem(cumsum(n)-n,n),[],1);
cx = count(owner,1); cy = count(owner,2);
ix = a(owner,1) + mod(k,cx);
iy = a(owner,2) + mod(floor(k./cx),cy);
iz = a(owner,3) + floor(k./(cx.*cy));
span = 2^17;                                    % keys stay below flintmax
keys = ix + span*(iy + span*iz);
end

function c = boxCorners(V)
lo = min(V,[],1); hi = max(V,[],1);
[x,y,z] = ndgrid([lo(1) hi(1)],[lo(2) hi(2)],[lo(3) hi(3)]);
c = [x(:) y(:) z(:)];
end

%% ===================== triangle geometry =====================
function [d,pa,pb] = triangleDistance(A,B)
% Exact distance between triangles, row by row. A, B: n x 3 x 3 (row, xyz, vertex).
% Non-crossing triangles are closest at an edge pair or a vertex over a face;
% crossing triangles are at zero.
n = size(A,1);
best = inf(n,1);
pa = zeros(n,3);
pb = zeros(n,3);
for i = 1:3
    for j = 1:3
        [s2,x,y] = segmentSegment(A(:,:,i),A(:,:,mod(i,3)+1),B(:,:,j),B(:,:,mod(j,3)+1));
        u = s2 < best;
        best(u) = s2(u); pa(u,:) = x(u,:); pb(u,:) = y(u,:);
    end
end
nA = cross(A(:,:,2)-A(:,:,1),A(:,:,3)-A(:,:,1),2);
nB = cross(B(:,:,2)-B(:,:,1),B(:,:,3)-B(:,:,1),2);
for i = 1:3
    [s2,q,ok] = pointOverFace(A(:,:,i),B,nB);
    u = ok & s2 < best;
    best(u) = s2(u); pa(u,:) = A(u,:,i); pb(u,:) = q(u,:);
    [s2,q,ok] = pointOverFace(B(:,:,i),A,nA);
    u = ok & s2 < best;
    best(u) = s2(u); pa(u,:) = q(u,:); pb(u,:) = B(u,:,i);
end
for i = 1:3
    [hit,x] = segmentCrossesFace(A(:,:,i),A(:,:,mod(i,3)+1),B,nB);
    best(hit) = 0; pa(hit,:) = x(hit,:); pb(hit,:) = x(hit,:);
    [hit,x] = segmentCrossesFace(B(:,:,i),B(:,:,mod(i,3)+1),A,nA);
    best(hit) = 0; pa(hit,:) = x(hit,:); pb(hit,:) = x(hit,:);
end
d = sqrt(best);
end

function [s2,x,y] = segmentSegment(p1,q1,p2,q2)
% Closest points between segments p1q1 and p2q2 (Ericson, Real-Time Collision Detection 5.1.9).
tiny = 1e-24;
d1 = q1 - p1; d2 = q2 - p2; r = p1 - p2;
a = sum(d1.^2,2); e = sum(d2.^2,2); f = sum(d2.*r,2);
c = sum(d1.*r,2); b = sum(d1.*d2,2);
denom = a.*e - b.^2;
s = zeros(size(a));
general = denom > 1e-12*a.*e;
s(general) = clamp01((b(general).*f(general) - c(general).*e(general))./denom(general));
t = (b.*s + f)./max(e,tiny);
low = t < 0;
t(low) = 0; s(low) = clamp01(-c(low)./max(a(low),tiny));
high = t > 1;
t(high) = 1; s(high) = clamp01((b(high) - c(high))./max(a(high),tiny));
pointA = a <= tiny;                              % segment 1 is a point
s(pointA) = 0; t(pointA) = clamp01(f(pointA)./max(e(pointA),tiny));
pointB = e <= tiny & ~pointA;                    % segment 2 is a point
t(pointB) = 0; s(pointB) = clamp01(-c(pointB)./max(a(pointB),tiny));
x = p1 + s.*d1;
y = p2 + t.*d2;
s2 = sum((x - y).^2,2);
end

function [s2,q,ok] = pointOverFace(p,F,nrm)
% Foot of p on the face plane, valid when it lies inside the face.
nn = sum(nrm.^2,2);
h = sum((p - F(:,:,1)).*nrm,2)./max(nn,realmin);
q = p - h.*nrm;
ok = nn > 0 & insideFace(q,F,nrm,nn);
s2 = h.^2.*nn;
end

function [hit,x] = segmentCrossesFace(p,q,F,nrm)
nn = sum(nrm.^2,2);
den = sum((q - p).*nrm,2);
s = sum((F(:,:,1) - p).*nrm,2)./den;
x = p + s.*(q - p);
hit = nn > 0 & den ~= 0 & s >= 0 & s <= 1;
hit(hit) = insideFace(x(hit,:),F(hit,:,:),nrm(hit,:),nn(hit));
end

function in = insideFace(q,F,nrm,nn)
in = true(size(q,1),1);
for i = 1:3
    a = F(:,:,i); b = F(:,:,mod(i,3)+1);
    in = in & sum(cross(b - a,q - a,2).*nrm,2) >= -1e-12*nn;
end
end

function x = clamp01(x)
x = min(max(x,0),1);
end

%% ===================== reporting =====================
function w = witnessAt(run,k,T,t)
p = run.pair(k);
w.distance = run.history(k);
w.movingTri = run.movingTri(p);
w.fixedTri = run.fixedTri(p);
w.movingPoint = run.movingPoint(k,:);
w.fixedPoint = run.fixedPoint(k,:);
w.movingPointDatum = (T(:,:,k).'*(w.movingPoint.' - t(:,k))).';
v = w.fixedPoint - w.movingPoint;
w.direction = v/max(norm(v),realmin);            % from moving to fixed surface
end

function id = partAt(cad,x)
% Moving part whose box is nearest the datum witness point (smallest box on a tie).
if ~isfield(cad,'partBox') || isempty(cad.partBox), id = 1; return, end
lo = reshape(min(cad.partBox,[],1),3,[]).';
hi = reshape(max(cad.partBox,[],1),3,[]).';
outside = sum(max(0,max(lo - x, x - hi)).^2,2);
volume = prod(hi - lo,2);
[~,id] = min(outside + 1e-12*volume);
end
