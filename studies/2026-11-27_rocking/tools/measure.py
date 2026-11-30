import json, struct, sys
import numpy as np
d=sys.argv[1]
g=json.load(open(d+'/geometry.json'))
def mesh(f):
    b=open(f,'rb').read(); nv,nf=struct.unpack('<2I',b[:8])
    V=np.frombuffer(b,dtype='<f4',count=3*nv,offset=8).reshape(-1,3).astype(float)
    F=np.frombuffer(b,dtype='<i4',count=3*nf,offset=8+12*nv).reshape(-1,3)
    return V,F
Vf,_=mesh(d+'/fixed_mesh.bin'); Vm,_=mesh(d+'/moving_mesh.bin')
mm=lambda a:np.round(np.asarray(a)*1000,1)
for n,V in(('fixed',Vf),('moving',Vm)): print(n,len(V),'min',mm(V.min(0)),'max',mm(V.max(0)),'size',mm(V.max(0)-V.min(0)))
A=np.vstack([Vf,Vm]); print('ALL min',mm(A.min(0)),'max',mm(A.max(0)),'size',mm(A.max(0)-A.min(0)))
ground=Vf[:,2].min(); print('ground z (lowest fixed vertex)',mm(ground))
# per-group boxes
box={}
for p in g['parts']:
    b=np.array(p['box']); grp=p['group'] if p['kind']!='attached' else 'ATTACHED'
    lo,hi=b.min(0),b.max(0)
    if grp in box: box[grp]=(np.minimum(box[grp][0],lo),np.maximum(box[grp][1],hi))
    else: box[grp]=(lo,hi)
for k,(lo,hi) in box.items(): print(f'{k:24s}',mm(lo),mm(hi),'size',mm(hi-lo))
allb=np.array([np.array(p['box']) for p in g['parts']]).reshape(-1,3)
print('moving parts bbox',mm(allb.min(0)),mm(allb.max(0)),'size',mm(allb.max(0)-allb.min(0)))
M=sum(p['cadMass'] for p in g['parts']); cg=sum(p['cadMass']*np.array(p['cg']) for p in g['parts'])/M
print('moving mass kg',round(M,3),'cg mm',mm(cg),'cg above ground',mm(cg[2]-ground))
for grp in sorted(set(p['group'] for p in g['parts'])):
    print('  mass',grp,round(sum(p['cadMass'] for p in g['parts'] if p['group']==grp),3))
gaps=sorted((p['referenceGap'],p['name'],p['nearestFixed']) for p in g['parts']); print('smallest gaps mm',[(round(a*1000,2),b,c) for a,b,c in gaps[:6]])
# fixed geometry in body's y/x footprint: what's under / beside the body
lo,hi=box['SHELL']
inx=(Vf[:,0]>lo[0])&(Vf[:,0]<hi[0])
side=Vf[inx & (Vf[:,2]>lo[2]) & (Vf[:,2]<hi[2])]
print('fixed verts beside body: y>body max nearest',mm(side[side[:,1]>hi[1]][:,1].min()) if (side[:,1]>hi[1]).any() else None,'; y<body min nearest',mm(side[side[:,1]<lo[1]][:,1].max()) if (side[:,1]<lo[1]).any() else None)
under=Vf[inx&(Vf[:,1]>lo[1])&(Vf[:,1]<hi[1])&(Vf[:,2]<lo[2])]
print('fixed under body top z',mm(under[:,2].max()) if len(under) else None)
# histogram of fixed z to find chassis structure levels
zs=np.round(Vf[:,2]*1000).astype(int); u,c=np.unique(zs,return_counts=True); print('fixed z levels (mm, count top)',sorted(zip(c,u))[-12:])
# low points under the central region (chassis belly clearance)
cen=Vf[(abs(Vf[:,0])<0.10)&(abs(Vf[:,1])<0.04)]
print('lowest fixed vertex in central 200x80 region',mm(cen[:,2].min()) if len(cen) else None)
ys=np.round(Vf[:,1]*1000).astype(int); print('fixed y range by z>ground+5:', mm(Vf[Vf[:,2]>ground+0.005][:,1].min()), mm(Vf[Vf[:,2]>ground+0.005][:,1].max()))
