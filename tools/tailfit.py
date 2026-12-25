import sys,numpy as np;from gl import G
r=sys.argv[1]+'/attachments/flybywire/Part_Exterior_'
for f in('Fuselage/model/A380_FUSELAGE_LOD02','Fuselage/model/A380_FUSELAGE'):
    g=G(r+f+'.gltf');nm=lambda s:[k for k,x in enumerate(g.N) if x.get('name')==s][0]
    print('==',f)
    for mesh,ref in(('Cube.369',['Cube.111','Cube.122','Cube.120','Cube.107']),('Cube.099',['Cube.110','Cube.126','Cube.112','Cube.374'])):
        if not any(x.get('name')==mesh for x in g.N):continue
        i=nm(mesh);p=g.g['meshes'][g.N[i]['mesh']]['primitives'][0];V=g.acc(p['attributes']['POSITION']).astype(float)
        if 'skin' not in g.N[i]:continue
        Q=np.concatenate([q[1] for n in ref for q in g.prims(nm(n))])
        sk=g.g['skins'][g.N[i]['skin']];IB=g.acc(sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1).astype(float)
        cand={'node':g.rest[i],'JM0':g.rest[sk['joints'][0]]@IB[0]}
        for k in g.chain(i)[:-1]+[sk['joints'][0]]:cand[g.N[k]['name']]=g.rest[k]
        from scipy.spatial import cKDTree
        for n,M in cand.items():
            P=V@M[:3,:3].T+M[:3,3];d=cKDTree(P).query(Q)[0];print(f'  {mesh} {n:24} mean dist to neighbours {d.mean():7.3f} m  bbox FGx {-P[:,2].max():.1f}..{-P[:,2].min():.1f} FGy {-P[:,0].max():.1f}..{-P[:,0].min():.1f}  diag {np.diag(M)[:3].round(2)}')
