"""Extract the vibration-model geometry from the live Fusion assembly.

Writes <exportDir>/geometry.json plus two binary mesh files. MATLAB reads them
with loadCadGeometry.m. Everything is in the simulation frame, SI units:
    simulation [x, y, z] = Fusion world [Z, X, Y]   (z up, cm -> m)

What counts as what (rules, not part lists, so CAD edits flow through):
  moving  every body under an occurrence named BOX_MOVING, plus every occurrence
          rigidly joined (joint, as-built joint or rigid group) to it, and
          anything rigidly joined to those. BOX_MOVING bodies are one part each;
          a joined assembly contributes one part per top-level occurrence.
  ignored keep-outs, interface markers and isolator envelopes (name rules below)
  fixed   every other solid body: chassis, tracks, lower brackets and pins.
  mounts  bodies named <TAG>_Pin_Upper (moving) and <TAG>_Pin_Lower (fixed),
          paired by TAG. Pin centre = bounding-box centre.
  sensor  a construction point named SENSOR / ACCELEROMETER on the moving side
          (BOX_MOVING or an assembly joined to it), otherwise the default lid
          point. Matches on the chassis are ignored; two on the moving side is an error.
  meshes  tessellated to a fixed chord tolerance (MESH_SURFACE_TOL_CM), written to
          geometry.json so MATLAB can take it off the measured mesh gaps.
"""
import adsk.core, adsk.fusion
import json, os, re, time, math, hashlib
from array import array

SCHEMA = 1
MOVING_ROOT = 'BOX_MOVING'
MOUNT_ORDER = ['ISO_ZP_L', 'ISO_ZP_R', 'ISO_ZN_L', 'ISO_ZN_R']   # matches the snapshot order
IGNORE_BODY = re.compile(r'(^KO_|^IF_|_KO(_|$)|envelope|keep.?out)', re.I)
IGNORE_OCC = re.compile(r'(keep.?out|^DATUMS)', re.I)
GASKET = re.compile(r'gasket', re.I)
SENSOR_NAME = re.compile(r'^(sensor|accelerometer|accel)', re.I)
DEFAULT_SENSOR = [0.025, -0.001, 0.0823]                        # m, simulation frame
MESH_QUALITY = adsk.fusion.TriangleMeshQualityOptions.LowQualityTriangleMesh
MESH_SURFACE_TOL_CM = 0.005     # chord error 0.05 mm (LowQuality alone gave ~0.24 mm on a 5 mm pin)
FIXED_SIDE = re.compile(r'_Pin_Lower$')                         # bodies that mark the chassis side


def sim(p):
    """Fusion world point (cm) -> simulation frame (m)."""
    return [p[2] * 0.01, p[0] * 0.01, p[1] * 0.01]


def sim_tensor(T):
    """Rotate a 3x3 tensor from Fusion axes to simulation axes (P T P')."""
    perm = [2, 0, 1]
    return [[T[perm[i]][perm[j]] for j in range(3)] for i in range(3)]


def _bbox(b):
    return [b.minPoint.x, b.minPoint.y, b.minPoint.z, b.maxPoint.x, b.maxPoint.y, b.maxPoint.z]


def _bbox_union(boxes):
    lo = [min(b[i] for b in boxes) for i in range(3)]
    hi = [max(b[i + 3] for b in boxes) for i in range(3)]
    return lo + hi


def _bbox_gap(a, b):
    d = [max(0.0, a[i] - b[i + 3], b[i] - a[i + 3]) for i in range(3)]
    return math.sqrt(sum(x * x for x in d))


def _corners_sim(bb):
    out = []
    for x in (bb[0], bb[3]):
        for y in (bb[1], bb[4]):
            for z in (bb[2], bb[5]):
                out.append(sim([x, y, z]))
    return out


def _solid_bodies(occ):
    # A body hidden by its own light bulb is reference geometry (e.g. the 9C
    # PositionDrawing body) and is skipped. Hiding a whole component for viewing
    # (the LID is usually hidden) does not remove it from the model.
    return [b for b in occ.bRepBodies
            if b.isSolid and b.isLightBulbOn and not IGNORE_BODY.search(b.name)]


def _under(occ, name):
    return any(seg.split(':')[0] == name for seg in occ.fullPathName.split('+'))


def _mass_props(bodies):
    """Volume (m^3), CG (sim, m), inertia about CG (sim, kg m^2), mass (kg), material label."""
    M = V = 0.0
    S = [0.0, 0.0, 0.0]
    J = [[0.0] * 3 for _ in range(3)]          # about world origin, Fusion axes, kg cm^2
    mats = set()
    for b in bodies:
        pp = b.physicalProperties
        m = pp.mass
        c = pp.centerOfMass
        ok, xx, yy, zz, xy, yz, xz = pp.getXYZMomentsOfInertia()
        # Fusion returns the products already as tensor entries (checked against
        # getPrincipalAxes/getPrincipalMomentsOfInertia on Chamfer_Plate_ZN_L).
        T = [[xx, xy, xz], [xy, yy, yz], [xz, yz, zz]]
        for i in range(3):
            for j in range(3):
                J[i][j] += T[i][j]
        M += m
        V += pp.volume
        S = [S[0] + m * c.x, S[1] + m * c.y, S[2] + m * c.z]
        if b.material:
            mats.add(b.material.name)
    c = [s / M for s in S]
    r2 = sum(x * x for x in c)
    Icg = [[J[i][j] - M * ((r2 if i == j else 0.0) - c[i] * c[j]) for j in range(3)] for i in range(3)]
    Icg = [[v * 1e-4 for v in row] for row in sim_tensor(Icg)]      # kg cm^2 -> kg m^2
    return V * 1e-6, sim(c), Icg, M, ', '.join(sorted(mats))


def _mesh(bodies, verts, faces):
    for b in bodies:
        calc = b.meshManager.createMeshCalculator()
        calc.setQuality(MESH_QUALITY)
        calc.surfaceTolerance = MESH_SURFACE_TOL_CM
        tm = calc.calculate()
        base = len(verts) // 3
        xyz = tm.nodeCoordinatesAsDouble
        for k in range(0, len(xyz), 3):
            verts.extend(sim(xyz[k:k + 3]))
        faces.extend(i + base for i in tm.nodeIndices)


def _rigid_partners(design):
    """Pairs of occurrences joined rigidly anywhere in the design."""
    pairs = []
    root = design.rootComponent
    rigid = adsk.fusion.JointTypes.RigidJointType
    for coll in (root.allJoints, root.allAsBuiltJoints):
        for j in coll:
            if j.isSuppressed or j.jointMotion.jointType != rigid:
                continue
            a, b = j.occurrenceOne, j.occurrenceTwo
            if a and b:
                pairs.append((a.fullPathName, b.fullPathName))
    for g in root.allRigidGroups:
        if g.isSuppressed:
            continue
        names = [o.fullPathName for o in g.occurrences]
        pairs += [(names[0], n) for n in names[1:]]
    return pairs


def _top_of(path, roots):
    """The attached top occurrence path that contains this occurrence path."""
    for r in roots:
        if path == r or path.startswith(r + '+'):
            return r
    return None


def _holds_fixed_side(path, occs):
    """True if the occurrence at path, or anything under it, holds a *_Pin_Lower
    body: it belongs to the chassis and must never move with the box."""
    for o in occs:
        p = o.fullPathName
        if p == path or p.startswith(path + '+'):
            if any(FIXED_SIDE.search(b.name) for b in o.bRepBodies):
                return True
    return False


def classify(design, log=print):
    root = design.rootComponent
    every = list(root.allOccurrences)
    occs = [o for o in every if not IGNORE_OCC.search(o.component.name)]
    box = [o for o in root.allOccurrences if o.component.name == MOVING_ROOT or o.name.split(':')[0] == MOVING_ROOT]
    if not box:
        raise RuntimeError('No occurrence named %s in "%s".' % (MOVING_ROOT, design.parentDocument.name))
    box_path = box[0].fullPathName

    def in_box(path):
        return path == box_path or path.startswith(box_path + '+')

    # Close over rigid connections to the moving box.
    pairs = _rigid_partners(design)
    attached, skipped = [], []
    grew = True
    while grew:
        grew = False
        for a, b in pairs:
            for x, y in ((a, b), (b, a)):
                x_moving = in_box(x) or _top_of(x, attached)
                y_moving = in_box(y) or _top_of(y, attached)
                if x_moving and not y_moving and y not in skipped:
                    # Attach the highest ancestor of y that is not an ancestor of the box
                    # and holds nothing on the chassis side (no lower pin). A joint into a
                    # chassis sub-assembly then takes only the part it is joined to, never
                    # the chassis around it.
                    segs = y.split('+')
                    cand = None
                    for k in range(1, len(segs) + 1):
                        c = '+'.join(segs[:k])
                        if box_path.startswith(c + '+') or c == box_path:
                            continue
                        if not _holds_fixed_side(c, every):
                            cand = c
                            break
                    if cand is None:
                        # y itself is chassis: a rigid joint ties the box to the chassis
                        skipped.append(y)
                        log('Rover vibration link: WARNING rigid joint from the moving box to '
                            '%s, which is on the chassis side; ignored (suppress it in Fusion).' % y)
                        continue
                    attached.append(cand)
                    grew = True

    parts, fixed = [], []
    for o in occs:
        bodies = _solid_bodies(o)
        if not bodies:
            continue
        p = o.fullPathName
        if in_box(p):
            for b in bodies:
                parts.append(dict(kind='box', name=b.name, group=o.component.name, bodies=[b]))
        elif _top_of(p, attached):
            top = _top_of(p, attached)
            grp = p[len(top) + 1:].split('+')[0].split(':')[0] if p != top else top.split(':')[0]
            hit = [x for x in parts if x['kind'] == 'attached' and x['group'] == grp and x['top'] == top]
            if hit:
                hit[0]['bodies'] += bodies
            else:
                parts.append(dict(kind='attached', name=grp, group=grp, top=top, bodies=list(bodies)))
        else:
            fixed += bodies
    # Bodies placed directly in the root component are not in any occurrence.
    fixed += _solid_bodies(root)
    return parts, fixed, attached, box_path, skipped


def _pins(parts, fixed):
    up, lo = {}, {}
    for p in parts:
        for b in p['bodies']:
            m = re.match(r'(.+)_Pin_Upper$', b.name)
            if m:
                up[m.group(1)] = b
    for b in fixed:
        m = re.match(r'(.+)_Pin_Lower$', b.name)
        if m:
            lo[m.group(1)] = b
    tags = [t for t in MOUNT_ORDER if t in up and t in lo]
    tags += sorted(t for t in up if t in lo and t not in tags)
    if not tags:
        raise RuntimeError('No *_Pin_Upper / *_Pin_Lower pairs found.')

    def centre(b):
        bb = _bbox(b.boundingBox)
        return sim([(bb[i] + bb[i + 3]) / 2 for i in range(3)])
    return tags, [centre(up[t]) for t in tags], [centre(lo[t]) for t in tags]


def _sensor(design, moving_roots):
    """The SENSOR construction point on the moving side, in world (sim) coordinates.
    Each occurrence is searched in its own assembly context, so a component used
    twice gives two candidates. Points on the chassis side are ignored."""
    def moving(path):
        return any(path == r or path.startswith(r + '+') for r in moving_roots)
    hits, ignored = [], []
    for occ in design.rootComponent.allOccurrences:
        for cp in occ.component.constructionPoints:
            if not SENSOR_NAME.search(cp.name):
                continue
            if moving(occ.fullPathName):
                pt = cp.createForAssemblyContext(occ).geometry
                hits.append((sim(pt.asArray()), cp.name, occ.fullPathName))
            else:
                ignored.append('%s in %s' % (cp.name, occ.fullPathName))
    for cp in design.rootComponent.constructionPoints:
        if SENSOR_NAME.search(cp.name):
            ignored.append('%s in the root component' % cp.name)
    if len(hits) > 1:
        raise RuntimeError('More than one sensor point on the moving box: %s. Keep one.' %
                           ', '.join('%s (%s)' % (h[1], h[2]) for h in hits))
    note = ('; ignored on the chassis side: ' + ', '.join(ignored)) if ignored else ''
    if hits:
        return hits[0][0], 'CAD construction point "%s" in %s%s' % (hits[0][1], hits[0][2], note)
    return DEFAULT_SENSOR, ('default lid point (add a construction point named SENSOR to the '
                            'moving box to drive it from CAD)' + note)


def _reference_gaps(parts, fixed, mm):
    fixed_bb = [_bbox(b.boundingBox) for b in fixed]
    gaps, nearest = [], []
    for p in parts:
        pbb = _bbox_union([_bbox(b.boundingBox) for b in p['bodies']])
        order = sorted(range(len(fixed)), key=lambda j: _bbox_gap(pbb, fixed_bb[j]))
        best, who = float('inf'), ''
        for j in order:
            if _bbox_gap(pbb, fixed_bb[j]) > best:
                break
            # body-to-body distance; a multi-body part takes the minimum over its bodies
            for b in p['bodies']:
                if _bbox_gap(_bbox(b.boundingBox), fixed_bb[j]) > best:
                    continue
                d = mm.measureMinimumDistance(b, fixed[j]).value
                if d < best:
                    best, who = d, fixed[j].name
        gaps.append(best * 0.01)
        nearest.append(who)
    return gaps, nearest


def document_references(doc):
    """doc.documentReferences, or [] for a document that is not top level."""
    try:
        return list(doc.documentReferences)
    except RuntimeError:
        return []


def _write_mesh(path, verts, faces):
    with open(path, 'wb') as f:
        array('I', [len(verts) // 3, len(faces) // 3]).tofile(f)
        array('f', verts).tofile(f)
        array('i', faces).tofile(f)


def export(doc, export_dir, log=print, source_extra=None):
    t0 = time.time()
    design = adsk.fusion.Design.cast(doc.products.itemByProductType('DesignProductType'))
    app = adsk.core.Application.get()
    os.makedirs(export_dir, exist_ok=True)
    parts, fixed, attached, box_path, skipped = classify(design, log)
    tags, body_pin, base_pin = _pins(parts, fixed)
    sensor, sensor_src = _sensor(design, [box_path] + attached)

    out_parts = []
    for p in parts:
        V, cg, Icg, M, mat = _mass_props(p['bodies'])
        rho = M / V if V > 0 else 0.0
        bb = _bbox_union([_bbox(b.boundingBox) for b in p['bodies']])
        out_parts.append(dict(
            name=p['name'], group=p['group'], kind=p['kind'], nBodies=len(p['bodies']),
            volume=V, cg=cg, unitDensityInertia=[[v / rho if rho else 0.0 for v in row] for row in Icg],
            cadMass=M, cadDensity=rho, cadMaterial=mat,
            isGasket=bool(GASKET.search(p['name'])), box=_corners_sim(bb)))
    gaps, nearest = _reference_gaps(parts, fixed, app.measureManager)
    for p, g, n in zip(out_parts, gaps, nearest):
        p['referenceGap'] = g
        p['nearestFixed'] = n

    # 7A box bodies first so MATLAB can drop the attached assemblies from the display
    vl, fl = [], []
    _mesh([b for p in parts if p['kind'] == 'box' for b in p['bodies']], vl, fl)
    n_box_vertices = len(vl) // 3
    _mesh([b for p in parts if p['kind'] != 'box' for b in p['bodies']], vl, fl)
    _write_mesh(os.path.join(export_dir, 'moving_mesh.bin'), vl, fl)

    # The fixed side is big and rarely changes: re-mesh only when its signature changes.
    # The bounding box alone misses edits inside it (a pocket, a moved hole), so the
    # signature also holds each body's volume, area and face/edge counts, its
    # occurrence path, and the mesh settings.
    def body_sig(b):
        ctx = b.assemblyContext.fullPathName if b.assemblyContext else ''
        return ([b.name, ctx] + [round(x, 4) for x in _bbox(b.boundingBox)] +
                [round(b.volume, 6), round(b.area, 5), b.faces.count, b.edges.count])
    sig = hashlib.sha1(json.dumps([[MESH_QUALITY, MESH_SURFACE_TOL_CM]] +
                                  [body_sig(b) for b in fixed]).encode()).hexdigest()
    meta_path = os.path.join(export_dir, 'geometry.json')
    fixed_mesh = os.path.join(export_dir, 'fixed_mesh.bin')
    old_sig = None
    if os.path.exists(meta_path):
        try:
            old_sig = json.load(open(meta_path)).get('fixedSignature')
        except Exception:
            pass
    remeshed = not (old_sig == sig and os.path.exists(fixed_mesh))
    if remeshed:
        vl, fl = [], []
        _mesh(fixed, vl, fl)
        _write_mesh(fixed_mesh + '.tmp', vl, fl)
        os.replace(fixed_mesh + '.tmp', fixed_mesh)

    refs_stale = any(r.isOutOfDate for r in document_references(doc))
    meta = dict(
        schema=SCHEMA, frame='simulation [x,y,z] = Fusion world [Z,X,Y], metres',
        source=dict(document=doc.name, version=doc.dataFile.versionNumber if doc.dataFile else None,
                    isModified=doc.isModified, referencesOutOfDate=refs_stale,
                    exportedAt=time.strftime('%Y-%m-%dT%H:%M:%S'), fusion=app.version),
        attachedAssemblies=[a.split(':')[0] for a in attached],
        mountNames=tags, bodyPin=body_pin, basePin=base_pin,
        sensor=sensor, sensorSource=sensor_src,
        parts=out_parts, nFixedBodies=len(fixed), fixedSignature=sig,
        meshes=dict(moving='moving_mesh.bin', fixed='fixed_mesh.bin', fixedRemeshed=remeshed,
                    movingBoxVertices=n_box_vertices, surfaceTolerance=MESH_SURFACE_TOL_CM * 0.01),
        skippedRigidLinks=[y.split(':')[0] for y in skipped],
        exportSeconds=None)
    if source_extra:
        meta['source'].update(source_extra)
    meta['exportSeconds'] = round(time.time() - t0, 1)
    tmp = meta_path + '.tmp'
    with open(tmp, 'w') as fh:
        json.dump(meta, fh, indent=1)
    os.replace(tmp, meta_path)          # atomic: MATLAB never reads a half-written file
    log('Rover vibration link: %d moving parts (%s attached), %d fixed bodies, min gap %.2f mm, %.1f s -> %s' % (
        len(out_parts), ', '.join(meta['attachedAssemblies']) or 'none', len(fixed),
        1000 * min(gaps), meta['exportSeconds'], meta_path))
    return meta
