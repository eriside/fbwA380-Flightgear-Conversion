import sys,numpy as np;from gl import G
r=sys.argv[1]+'/attachments/flybywire/'
def ang(R):return np.degrees(np.arccos(np.clip((np.trace(R)-1)/2,-1,1)))
L=['Wings/model/A380_WINGS_LOD01','Fuselage/model/A380_FUSELAGE_LOD02','Gear_Nose/model/A380_GEAR_NOSE_LOD01','Gear_Wing_LH/model/A380_GEAR_WING_LH','Gear_Body_LH/model/A380_GEAR_BODY_LH_LOD00','Gear_Wing_RH/model/A380_GEAR_WING_RH']
for f in L[int(sys.argv[2])::6]:
    g=G(r+'Part_Exterior_'+f+'.gltf');lo=np.full(3,9e9);hi=-lo;flip=[0,0]
    for i,n in enumerate(g.N):
        if 'mesh' in n and 'BOUNDS' not in n['name']:
            for m,P,N,uv,T,j in g.prims(i):
                if np.abs(P).max()<100: lo=np.minimum(lo,P.min(0));hi=np.maximum(hi,P.max(0))
                fn=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]);d=(fn*N[T[:,0]]).sum(1);flip[0]+=(d>0).sum();flip[1]+=(d<0).sum()
    print('==',f,'bbox',lo.round(2),hi.round(2),'winding ok/flipped',flip)
    for a,(ch,t0,t1) in g.an.items():
        if 'flex' in a.lower() or 'REV' in a:continue
        S=[g.globs({a:p}) for p in(0,.25,.5,.75,1)];best=max({c[0] for c in ch},key=lambda n:max(np.abs(S[k][n]-S[0][n]).max() for k in range(5)))
        I=np.linalg.inv(g.rest[best]);D=[s[best]@I for s in S]
        print(f'  {a:28}{t1-t0:6.2f}s {g.N[best]["name"]:24} pos',g.rest[best][:3,3].round(2),'ang',[round(float(ang(d[:3,:3]/np.cbrt(np.linalg.det(d[:3,:3])))),1) for d in D],'move',[round(float(np.linalg.norm(s[best][:3,3]-g.rest[best][:3,3])),2) for s in S])
