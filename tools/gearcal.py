import sys,json,numpy as np;from gl import G;from conv import PARTS
Z={'gear_nose':(0,['NLG_LH_WHEEL','NLG_RH_WHEEL'],2.239),'gear_body_l':(1,['TIRE'],2.356),'gear_body_r':(2,['TIRE'],2.356),'gear_wing_l':(3,['WHEEL'],2.356),'gear_wing_r':(4,['WHEEL'],2.356)}
r={}
for n,(i,w,rad) in Z.items():
    g=G(f'{sys.argv[1]}/attachments/flybywire/{PARTS[n][0]}.gltf');a=next(iter(PARTS[n][1]))
    tn=[c for k,c in enumerate(sorted({c[0] for q in g.an for c in g.an[q][0] if 'tire' in q.lower()}))]
    ps=np.linspace(0,1,11);z=[];x=[];y=[]
    for p in ps:
        M=g.globs({a:p});q=np.array([M[t][:3,3] for t in tn])/.3048;z.append(float(q[:,1].min()-rad));x.append(float(q[:,2].mean()));y.append(float(-q[:,0].mean()))
    r[i]=dict(p=list(ps),z=z);print(n,'wheel bottom ft',np.round(z,2),'x',round(x[-1],2),'y',round(y[-1],2),[g.N[t]['name'] for t in tn][:6])
json.dump(r,open('gearcal.json','w'))
