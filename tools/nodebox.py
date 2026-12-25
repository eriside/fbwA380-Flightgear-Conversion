import sys,numpy as np,collections;from gl import G
r=sys.argv[1]+'/attachments/flybywire/Part_Exterior_';f,mode=sys.argv[2:4];g=G(r+f+'.gltf')
for i,n in enumerate(g.N):
    if 'mesh' not in n:continue
    if mode=='tail' and not any(x in n['name'] for x in('Cube','Static','LOGO')):continue
    if mode=='skin' and 'skin' not in n:continue
    for m,P,N,uv,T,(j,w) in g.prims(i):
        s=n['name'][:28]+f" v{len(P)} t{len(T)} mat {g.g['materials'][m]['name'] if m is not None else None} x {-P[:,2].max():.1f} {-P[:,2].min():.1f} y {-P[:,0].max():.1f} {-P[:,0].min():.1f}"
        if mode=='skin':
            c=collections.Counter();dom=j[np.arange(len(j)),w.argmax(1)]
            for q in dom:c[g.N[q]['name']]+=1
            s+=' | '+', '.join(f'{k}:{v}' for k,v in c.most_common() if 'FLEX' not in k)[:330]
        else:
            L=g.chain(i);s+=' | '+'>'.join(g.N[k]['name'] for k in L[-3:])+f' scale {np.cbrt(np.linalg.det(g.rest[i][:3,:3])):.3f}'
        print(s)
