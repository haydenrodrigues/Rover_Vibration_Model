"""Rebuild the mount-geometry variants used in this study from the frozen v8 snapshot (cad_chamfer/).
Only geometry.json changes; the meshes are copied unchanged. Run from this folder: python3 make_variants.py
  cad_vertical    base pin straight below each body pin, same pin length
  cad_angNN       pin leaned NN deg from vertical, same horizontal lean direction and length as v8 (35 deg)
  cad_xNN         both pins of every mount shifted fore-aft to x = +/-NN mm
  cad_ang35r      35 deg, both pins raised 11.1 mm (crossbar protrusion limit)
"""
import json, os, shutil
import numpy as np

here = os.path.dirname(os.path.abspath(__file__))
src = os.path.join(here, 'cad_chamfer')
g0 = json.load(open(os.path.join(src, 'geometry.json')))
B = np.array(g0['bodyPin']); P = np.array(g0['basePin'])
d = B - P; L = np.linalg.norm(d, axis=1)

def write(name, body, base):
    out = os.path.join(here, name)
    if os.path.exists(out): shutil.rmtree(out)
    shutil.copytree(src, out)
    g = dict(g0); g['bodyPin'] = body.tolist(); g['basePin'] = base.tolist()
    json.dump(g, open(os.path.join(out, 'geometry.json'), 'w'), indent=1)

write('cad_vertical', B, B - np.c_[np.zeros(4), np.zeros(4), L])
h = d[:, :2] / np.linalg.norm(d[:, :2], axis=1, keepdims=True)
for a in [0, 10, 20, 30, 35, 40, 49, 50, 58, 60, 68, 70]:
    t = np.radians(a)
    write(f'cad_ang{a:02d}', B, B - np.c_[h*np.sin(t), np.cos(t)*np.ones(4)]*L[:, None])
for X in [80, 100]:
    sh = np.sign(B[:, 0])*X/1000 - B[:, 0]
    s3 = np.c_[sh, 0*sh, 0*sh]
    write(f'cad_x{X}', B + s3, P + s3)
# 35 deg, both pins raised 11.1 mm so the base bracket bottom meets the crossbar limit (34.3 - 5 = 29.3 mm)
dz = np.array([0, 0, (36.3 - 25.2)/1000])
write('cad_ang35r', B + dz, P + dz)
print('variants written')
