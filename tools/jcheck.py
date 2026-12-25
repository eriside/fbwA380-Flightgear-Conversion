import sys,glob,os,numpy as np;from gl import G
for f in glob.glob(sys.argv[1]+'/attachments/flybywire/Part_Exterior*/model/*.gltf'):
    g=G(f)
    for i,n in enumerate(g.N):
        if 'skin' not in n or 'mesh' not in n: continue
        nj=len(g.g['skins'][n['skin']]['joints'])
        for p in g.g['meshes'][n['mesh']]['primitives']:
            A=p['attributes']
            if 'JOINTS_0' not in A: continue
            J=g.acc(A['JOINTS_0']).astype(int);W=g.acc(A['WEIGHTS_0']).astype(float);k=W.shape[1];bad=J[:,:k]>=nj
            if bad.any():
                r=np.where(bad.any(1))[0][0];print(os.path.basename(f),n['name'],'joints',nj,'nverts',len(J),'bad',bad.sum(),'max weight on bad',round(float(W[bad].max()),4),'J',J[r],'W',W[r].round(3),'maxJ',J[:,:k].max(),'weightsum',W.sum(1).min().round(3),W.sum(1).max().round(3))
