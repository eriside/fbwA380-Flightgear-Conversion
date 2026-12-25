import sys,numpy as np;from gl import G
r=sys.argv[1]+'/attachments/flybywire/Part_Exterior_'
for f in ['Fuselage/model/A380_FUSELAGE_LOD02','Wings/model/A380_WINGS_LOD01']:
    g=G(r+f+'.gltf')
    for q,sk in enumerate(g.g['skins']):
        IB=g.acc(sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1).astype(float);J=[g.rest[j]@IB[k] for k,j in enumerate(sk['joints'])]
        par=g.par.get(sk['joints'][0]);d=[np.abs(x-J[0]).max() for x in J]
        print(f[:8],'skin',q,'n',len(J),'IB',len(IB),'skeleton',sk.get('skeleton'),'first',g.N[sk['joints'][0]]['name'],'t0',J[0][:3,3].round(2),'spread',np.round(d,2)[:70].tolist() if len(d)<14 else (max(d).round(3),int(np.argmax(d)),g.N[sk['joints'][int(np.argmax(d))]]['name']))
        for i,n in enumerate(g.N):
            if n.get('skin')==q:
                for p in g.g['meshes'][n['mesh']]['primitives']:
                    A=p['attributes'];u=np.unique(g.acc(p['indices'])[:,0]);x=p['extras']['ASOBO_primitive'];V=g.acc(A['JOINTS_0'])[:].astype(int);W=g.acc(A['WEIGHTS_0']);print('   ',n['name'],'node t',np.round(g.rest[i][:3,3],2),{k:v for k,v in x.items() if 'Vertex' in k or 'Start' in k},'joints',sorted(set(V[:,:W.shape[1]][W>0.02].tolist()))[:70] if len(J)<14 else (V.min(),V.max()),W.shape)
