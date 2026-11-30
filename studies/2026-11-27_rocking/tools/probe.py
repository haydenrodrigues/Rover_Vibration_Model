import json, struct, sys
import numpy as np
d=sys.argv[1]
def mesh(f):
    b=open(f,'rb').read(); nv,nf=struct.unpack('<2I',b[:8])
    return np.frombuffer(b,dtype='<f4',count=3*nv,offset=8).reshape(-1,3).astype(float), np.frombuffer(b,dtype='<i4',count=3*nf,offset=8+12*nv).reshape(-1,3)
Vf,Ff=mesh(d+'/fixed_mesh.bin'); Vm,Fm=mesh(d+'/moving_mesh.bin')
mm=lambda a:np.round(np.asarray(a)*1000,1)
def rng(S,lab):
    print(lab, len(S), 'x',mm([S[:,0].min(),S[:,0].max()]),'y',mm([S[:,1].min(),S[:,1].max()]),'z',mm([S[:,2].min(),S[:,2].max()]))
rng(Vf[Vf[:,1]>0.125],'fixed y>125'); rng(Vf[Vf[:,1]<-0.125],'fixed y<-125')
for t in (0.130,0.120,0.110,0.100):
    S=Vf[abs(Vf[:,1])>t]; print(f' |y|>{t*1000:.0f}: n={len(S)}')
rng(Vf[Vf[:,2]>0.0815],'fixed z>81.5')
# connected components of fixed mesh -> body list with bbox
n=len(Vf); parent=np.arange(n)
def find(a):
    while parent[a]!=a: parent[a]=parent[parent[a]]; a=parent[a]
    return a
for a,b,c in Ff:
    for u,v in((a,b),(a,c)):
        ru,rv=find(u),find(v)
        if ru!=rv: parent[ru]=rv
roots=np.array([find(i) for i in range(n)])
comps={}
for r in np.unique(roots):
    S=Vf[roots==r]; comps[r]=(S.min(0),S.max(0),len(S))
print('fixed components',len(comps))
def show(cond,lab,k=8):
    sel=[(v) for v in comps.values() if cond(v)]
    sel.sort(key=lambda v:-(v[1]-v[0]).prod())
    print(lab,len(sel))
    for lo,hi,c in sel[:k]: print('   ',mm(lo),mm(hi),'size',mm(hi-lo),c)
show(lambda v:abs(v[1][1])>0.125 or abs(v[0][1])>0.125,'comps reaching |y|>125')
show(lambda v:v[1][2]>0.0815,'comps reaching z>81.5')
show(lambda v:v[0][2]<-0.010,'comps reaching z<-10 (ground contact)',5)
# between tracks: comps whose y-range within +-90
show(lambda v:v[0][1]>-0.09 and v[1][1]<0.09,'comps between tracks (|y|<90)',12)
# clearance moving->fixed (vertex-to-vertex, plus nearest)
try:
    from scipy.spatial import cKDTree
    t=cKDTree(Vf); dd,ii=t.query(Vm)
    o=np.argsort(dd)[:10]
    print('min vertex-vertex gap moving->fixed mm', [ (round(dd[i]*1000,2), tuple(mm(Vm[i])), tuple(mm(Vf[ii[i]]))) for i in o[:6]])
except ImportError: print('no scipy')
print('=== width drivers')
show(lambda v:v[0][1]<-0.129,'comps with y<-129',10)
show(lambda v:v[1][1]>0.129,'comps with y>129',10)
show(lambda v:v[1][2]>0.0825,'comps with z>82.5',6)
show(lambda v:v[0][2]<-0.018,'comps with z<-18',4)
show(lambda v:v[0][0]<-0.172 or v[1][0]>0.174,'comps at length extremes',6)
# belly: lowest fixed geometry between tracks inner edges (|y|<78)
B=Vf[abs(Vf[:,1])<0.078]; print('between-track fixed: zmin',mm(B[:,2].min()),'at',mm(B[B[:,2].argmin()]))
