"""MSFS glTF part -> AC3D + FlightGear animation XML.  usage: conv.py rawdir outdir partname"""
import sys,numpy as np,os
from collections import defaultdict
from gl import G
X=lambda v:np.stack([-v[...,2],-v[...,0],v[...,1]],-1)          # glTF -> FG body (x aft, y right, z up)
C=np.array([[0,0,-1],[-1,0,0],[0,1,0]],float)
SURF='surface-positions/';AF='/sim/model/a380x/'
def ctl(p,s=1):return dict(prop=p,a=.5*s,b=.5)     # -1..1 -> anim 0..1
def one(p,s=1,b=0):return dict(prop=p,a=s,b=b)
W={}
for s,S in(('l','left'),('r','right')):
    W[f'{s}_flap_percent_key']=one(SURF+'flap-pos-norm');W[f'{s}_slat_percent_key']=one(SURF+'slat-pos-norm')
    for i in range(1,9):W[f'{s}_spoiler{i}_key']=one(AF+f'spoiler-{S}[{i}]')
    for i in(1,2,3):W[f'{s}_aileron{i}_percent_key']=ctl(AF+f'aileron-{S}')
for e in range(4):W[f'N1_{e+1}_anim']=dict(spin=f'engines/engine[{e}]/n1',f=29.)
W['thrust_rev_1']=one('engines/engine[1]/reverser-pos-norm');W['thrust_rev_2']=one('engines/engine[2]/reverser-pos-norm')
F={'trimtab_elevator_key':one(AF+'ths-anim')}
for s,S in(('l','left'),('r','right')):
    for k in('inner','outer'):F[f'{s}_{k}_elevator_deflection']=ctl(AF+'elevator')
F['lower_rudder_percent_key']=F['upper_rudder_percent_key']=ctl(AF+'rudder')
for s,i in(('l',0),('r',1)):
    F[f'{s}_body_gear_door']=F[f'{s}_blg_inner_door']=one(AF+f'gear-door[{1+i}]');F[f'{s}_wing_gear_door']=one(AF+f'gear-door[{3+i}]')
for i in range(10):F[f'ANIM_DOOR_M{i//2+1}{"LR"[i%2]}']=one(AF+f'door-pos[{i}]')
F['fwd_door_cargo']=one(AF+'door-pos[11]');F['aft_door_cargo']=one(AF+'door-pos[12]')
F['c_gear_door1']=one(AF+'gear-door[0]');F['c_gear']=one(AF+'gear-anim[0]')
def gear(k,g,extra={}):return {k:one(AF+f'gear-anim[{g}]'),**extra}
tire=lambda g:dict(spin=f'gear/gear[{g}]/rollspeed-ms',f=13.6)
PARTS={
 'wings':('Part_Exterior_Wings/model/A380_WINGS_LOD01',W,0),   # + skinned surfaces from LOD00, see SRC
 'fuselage':('Part_Exterior_Fuselage/model/A380_FUSELAGE',F,.003),
 'gear_nose':('Part_Exterior_Gear_Nose/model/A380_GEAR_NOSE_LOD01',gear('c_gear',0,{'c_wheel':ctl(AF+'nosewheel'),'c_tire_anim_LH':tire(0),'c_tire_anim_RH':tire(0)}),.005),
 'gear_body_l':('Part_Exterior_Gear_Body_LH/model/A380_GEAR_BODY_LH_LOD00',gear('l_b_gear',1,{k:tire(1) for k in('LL_TIRE_KEY','LR_TIRE_KEY','B_TIRE_KEY')}),.008),
 'gear_body_r':('Part_Exterior_Gear_Body_RH/model/A380_GEAR_BODY_RH_LOD00',gear('r_b_gear',2,{k:tire(2) for k in('RL_TIRE_KEY','RR_TIRE_KEY','B_TIRE_KEY')}),.008),
 'gear_wing_l':('Part_Exterior_Gear_Wing_LH/model/A380_GEAR_WING_LH',gear('l_w_gear',3,{'l_tire_key':tire(3)}),.008),
 'gear_wing_r':('Part_Exterior_Gear_Wing_RH/model/A380_GEAR_WING_RH',gear('r_w_gear',4,{'L_TIRE_KEY':tire(4)}),.008)}
import re
SKIP=re.compile('Rudder_Cables|KEYBOARD2|RAIN|_ICE|SUNBLOCKER|OCCLUDER|GLASS_SET|INVISIBLE|PUSHBUTTON_DECAL|LOVIS|SUNSHADES|WINDSHIELD_4k|A380X_WINDSHIELD|FRONT_GLASS|mikes_cables|LIGHT_|BACKLIGHT|PEDESTAL_SCREWS|OVHD_SCREWS',re.I)
SCREEN=re.compile('^(SCREEN_|FCU$|CLOCK$|RTPI$|BAT$)',re.I)
# integral lighting: materials with an emissive texture. Knob LIGHTING_Knob_Glareshield_3 dims the glareshield (between z 2.90 and 3.08), LIGHTING_Knob_Panel all the rest
LIT=re.compile('DECAL_EMIS|KNOB|PEDESTAL02|MIP03')
def area(P,T):z=X(P)[T].mean(1)[:,2];return ((z>2.9)&(z<3.08)).astype(int)
ALIGHT=('integ','fcu','fireapu','fire1','fire2','fire3','fire4')
def fire(P,T):   # fire handles: one object each, red only with a fire warning; 5 groups from left to right
    y=X(P)[T].mean(1)[:,1];return 2+np.abs(y[:,None]-np.array([-.237,-.111,-.044,.044,.111])).argmin(1)
def flood(n):return 'mip' if re.search('MIP|DECAL|GLARESHIELD',n) and 'KNOB01' not in n else 'ped' if 'PEDESTAL' in n else 'amb'
def cockgrid(n):
    if SCREEN.match(n) or 'DECAL' in n or 'STICKER' in n:return 0
    if re.search('KNOB|KEYBOARD',n):return .0016
    if re.search('AFT_|SEAT|LEATHER|SIDEBOARD|MISC|RUDDER',n):return .005
    return .0022
CK={'flaps_lever':one('controls/flight/flaps'),'lever_speed_brake':one('controls/flight/speedbrake'),'lever_landing_gear':one('controls/gear/gear-down'),
 'lever_parking_brake':one('controls/gear/brake-parking'),'pedals_lever_l_r':ctl('controls/flight/rudder'),
 'yoke_lever_stick1_l_r':ctl('controls/flight/aileron'),'yoke_lever_stick_fore1_aft':ctl('controls/flight/elevator'),
 **{f'SWITCH_ENGINES_ENG{i+1}':one(AF+f'master[{i}]') for i in range(4)},**{f'KNOB_OVHD_ADIRS_{i}':one(AF+f'kn/ir{i}',.5) for i in(1,2,3)},
 'KNOB_ENGINES_MODE':one(AF+'kn/engmode',.5),'KNOB_OVHD_AIRCOND_XBLEED':one(AF+'kn/xbleed',.5),'KNOB_OVHD_AIRCOND_PACKFLOW':one(AF+'kn/packflow',1/3),'KNOB_SWITCHING_BRK':one(AF+'brk-knob',.2),
 'KNOB_EFIS_CS_ROSE':one(AF+'efis[0]/mode',.25),'KNOB_EFIS_FO_ROSE':one(AF+'efis[1]/mode',.25),'KNOB_EFIS_CS_RANGE':one(AF+'efis[0]/rng-pos'),'KNOB_EFIS_FO_RANGE':one(AF+'efis[1]/rng-pos'),
 'LIGHTING_Knob_Panel':one(AF+'kn/integ'),'LIGHTING_Knob_Glareshield':one(AF+'kn/fldmip'),'LIGHTING_Knob_Pedestal':one(AF+'kn/fldped'),'LIGHTING_Knob_Ambient':one(AF+'kn/amb'),'SWITCH_OVHD_INTLT_STORM':one(AF+'kn/storm'),
 'SWITCH_OVHD_INTLT_ANNLT':one(AF+'kn/annlt',-.5,1),'SWITCH_OVHD_INTLT_SEATBELT':one(AF+'kn/signs',-.5,1),'SWITCH_OVHD_INTLT_NOSMOKING':one(AF+'kn/nosmk',-.5,1),'SWITCH_OVHD_INTLT_EMEREXIT':one(AF+'kn/exit',-.5,1),
 'SWITCH_OVHD_EXTLT_STROBE':one('controls/lighting/strobe',-1,1),'SWITCH_OVHD_EXTLT_NAVLOGO':one('controls/lighting/nav-lights',-1,1),'SWITCH_OVHD_EXTLT_BEACON':one('controls/lighting/beacon',-1,1),'SWITCH_OVHD_EXTLT_LANDL':one('controls/lighting/landing-lights',-1,1),'SWITCH_OVHD_EXTLT_NOSE':one('controls/lighting/taxi-light',-1,1),'SWITCH_OVHD_EXTLT_RWY':one('controls/lighting/turn-off-lights',-1,1),'SWITCH_OVHD_EXTLT_WING':one('controls/lighting/wing-lights',-1,1),'SWITCH_OVHD_EXTLT_LOGO':one('controls/lighting/logo-lights',-1,1),
 **{f'throttle_lever_{i+1}':one(AF+f'tla-anim[{i}]') for i in range(4)}}
PARTS['cockpit']=('Part_Interior_Cockpit/model/A380_COCKPIT_LOD00',CK,cockgrid)
SRC={'wings':[('Part_Exterior_Wings/model/A380_WINGS_LOD01',lambda n:'skin' not in n),
              ('Part_Exterior_Wings/model/A380_WINGS',lambda n:'skin' in n or 'MFTF' in n['name'])]}
STATIC={'Cylinder.230','Cylinder.164'}       # spoiler bays, rigged on one side only
class Multi:
    def __init__(s,l):s.l=l
def comps(P,T):
    _,w=np.unique(np.round(P,4),axis=0,return_inverse=True);w=w.reshape(-1);lab=np.arange(w.max()+1);t=w[T]
    while True:
        m=lab[t].min(1);new=lab.copy();np.minimum.at(new,t.reshape(-1),np.repeat(m,3));new=new[new]
        if (new==lab).all():return lab[w]
        lab=new
def rotvec(R):
    from math import acos,pi
    c=np.clip((np.trace(R)-1)/2,-1,1);a=acos(c)
    if a<1e-5:return np.zeros(3)
    if a>pi-1e-3:
        B=(R+np.eye(3))/2;k=np.argmax(np.diag(B));return B[k]/np.sqrt(B[k,k])*a
    return np.array([R[2,1]-R[1,2],R[0,2]-R[2,0],R[1,0]-R[0,1]])/(2*np.sin(a))*a
def main(raw,out,name):
    rel,drv0,grid=PARTS[name];mats=[];grp=defaultdict(list);GS=[];miss=[]
    for rel,flt in SRC.get(name,[(rel,lambda n:True)]):
        g=G(f'{raw}/attachments/flybywire/{rel}.gltf');gi=len(GS);GS.append(g);mo=len(mats);mats+=[dict(x,_g=g) for x in g.g.get('materials',[])]
        miss+=[a for a in drv0 if a not in g.an]
        tg={a:{c[0] for c in g.an[a][0]} for a in drv0 if a in g.an}
        def key(j):
            ch=g.chain(j);r=[]
            for a in tg:
                h=[k for k,n in enumerate(ch) if n in tg[a]]
                if h:r.append((h[0],a,ch[h[-1]]))
            return tuple((gi,a,n) for _,a,n in sorted(r))
        kc={}
        for i,n in enumerate(g.N):
            if 'mesh' not in n or 'BOUNDS' in n.get('name','') or not flt(n):continue
            for m,P,N,uv,T,(jt,wt) in g.prims(i):
                mt=g.g['materials'][m] if m is not None else {}
                if 'ASOBO_material_invisible' in mt.get('extensions',{}) or not len(T):continue
                M=None if m is None else m+mo;mn=mt.get('name','')
                if re.search('registration',mn,re.I) or 'registration' in str(g.g['images'][0:0]):continue
                if name=='cockpit':
                    if SKIP.search(mn):continue
                    if 'DECAL' in mn or 'STICKER' in mn:P=P+N/np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-6)*.0004
                if n['name'] in STATIC:grp[()].append((M,P,uv,T));continue
                dom=jt[np.arange(len(jt)),wt.argmax(1)]
                for j in np.unique(jt):kc.setdefault(int(j),key(int(j)))
                ks=[kc[int(j)] for j in dom]
                if len(set(ks))==1:sel={ks[0]:np.ones(len(T),bool)}
                else:                      # rigid motion per connected component: heaviest joint wins
                    lab=comps(P,T);sel=defaultdict(lambda:np.zeros(len(T),bool));tl=lab[T[:,0]]
                    for l in np.unique(tl):
                        vs=lab==l;sc=defaultdict(float)
                        for j,w in zip(jt[vs].ravel(),wt[vs].ravel()):
                            if w>0:sc[kc[int(j)]]+=w
                        sel[max(sc,key=sc.get)]|=tl==l
                for k,s in sel.items():grp[k].append((M,P,uv,T[s]))
    drv=drv0;miss=[a for a in set(miss) if miss.count(a)==len(GS)]
    os.makedirs(out,exist_ok=True);tris=0;L=['AC3Db'];mi=[]
    for m in [{k:v for k,v in x.items() if k!='_g'} for x in mats] or [{}]:
        e=min(1,max(m.get('emissiveFactor',[0])));b=m.get('pbrMetallicRoughness',{}).get('baseColorFactor',[1,1,1,1]);tr=.35 if m.get('alphaMode')=='BLEND' and 'DECAL' not in m.get('name','') else 0
        em='0.9 0.9 0.9' if name=='cockpit' and SCREEN.match(m.get('name','')) else '0 0 0'
        c=' '.join(f'{(x**(1/2.2)):.3f}' for x in b[:3]);L.append(f'MATERIAL "{m.get("name","m")}" rgb {c} amb {c} emis {em} spec 0.25 0.25 0.25 shi 40 trans {tr}')
    objs=[];meta=[];lit={}
    for q,(k,items) in enumerate(sorted(grp.items(),key=lambda x:str(x[0]))):
        by=defaultdict(list)
        for m,P,uv,T in items:
            if name=='cockpit' and m is not None and LIT.search(mats[m].get('name','')) and 'emissiveTexture' in mats[m]:
                a_=fire(P,T) if 'FIRE' in mats[m]['name'] else area(P,T)
                for a in range(7):
                    if (a_==a).any():by[(m,a)].append((P,uv,T[a_==a]))
            else:by[(m,None)].append((P,uv,T))
        for (m,ar),l in by.items():
            o=0;PP=[];UU=[];TT=[]
            for P,uv,T in l:PP.append(P);UU.append(uv);TT.append(T+o);o+=len(P)
            P=X(np.concatenate(PP));uv=np.concatenate(UU);T=np.concatenate(TT)[:,::-1]   # MSFS winding is reversed
            gr=grid(mats[m].get('name','')) if callable(grid) else grid;q_=np.round(P/gr) if gr else np.round(P,4 if name!='cockpit' else 5);_,f,w=np.unique(q_,axis=0,return_index=True,return_inverse=True);w=w.reshape(-1);t=w[T]
            ok=(t[:,0]!=t[:,1])&(t[:,1]!=t[:,2])&(t[:,0]!=t[:,2]);T=T[ok];t=t[ok]
            if not len(t):continue
            us=np.unique(t);rm=np.zeros(len(f),int);rm[us]=np.arange(len(us));V=P[f[us]];t=rm[t]
            mt=mats[m] if m is not None else {};nm=mt['name'] if SCREEN.match(mt.get('name','')) and name=='cockpit' else f'{name}.{q}.{m}'+('' if ar is None else 'ifABCDE'[ar]);tx=mt.get('pbrMetallicRoughness',{}).get('baseColorTexture')
            H=[f'OBJECT poly',f'name "{nm}"']
            g=mt.get('_g');img=lambda ix:g.g['images'][g.g['textures'][ix].get('source',g.g['textures'][ix].get('extensions',{}).get('MSFT_texture_dds',{}).get('source'))]['uri'].split('\\')[-1].split('.')[0].lower()+'.dds'
            nrm=None
            if name=='cockpit' and SCREEN.match(nm):H.append('texture "Textures/screen.png"')
            elif tx is not None:H.append(f'texture "Textures/{img(tx["index"])}"')
            if 'normalTexture' in mt:nrm=img(mt['normalTexture']['index'])
            H.append('crease 40.0');H.append(f'numvert {len(V)}')
            H+=[f'{a:.4f} {c:.4f} {-b:.4f}' for a,b,c in V];H.append(f'numsurf {len(t)}');sf='0x30' if mt.get('doubleSided') else '0x10'
            for tt,vv in zip(T,t):
                H.append(f'SURF {sf}\nmat {m or 0}\nrefs 3');H+=[f'{v} {uv[r][0]:.5f} {(1-uv[r][1] if SCREEN.match(nm) else uv[r][1]):.5f}' for r,v in zip(tt,vv)]
            H.append('kids 0');objs.append('\n'.join(H));meta.append((nm,k,mt,nrm));lit[nm]=(ar,img(mt['emissiveTexture']['index']) if ar is not None else None);tris+=len(t)
    L+=['OBJECT world',f'kids {len(objs)}']+objs;open(f'{out}/{name}.ac','w').write('\n'.join(L)+'\n')
    # --- animations
    A=['<?xml version="1.0"?>','<!-- generated by tools/conv.py from FlyByWire A380X, 3D assets CC BY-NC 4.0 -->','<PropertyList>',f' <path>{name}.ac</path>'];nob=defaultdict(list);eff=defaultdict(list);litm=defaultdict(list)
    for nm,k,mt,nrm in meta:
        if k:nob[k].append(nm)
        if lit[nm][0] is not None and mt.get('alphaMode')!='BLEND':litm[lit[nm]].append(nm)
        elif not SCREEN.match(nm):eff[(nrm,mt.get('alphaMode')=='BLEND')].append(nm)
    on=lambda l:''.join(f'<object-name>{x}</object-name>' for x in l);eul=0;wmax=0
    tab=lambda x,y:'<interpolation>'+''.join(f'<entry><ind>{a:.4f}</ind><dep>{b:.4f}</dep></entry>' for a,b in zip(x,y))+'</interpolation>'
    cache={}
    def anim(l,gi,a,n):
        nonlocal eul
        g=GS[gi]
        d=drv[a];c=X(g.rest[n][:3,3]);r=[]
        ps=np.linspace(0,1,5 if 'spin' in d else 21)
        if (gi,a,n) not in cache:
            D=[]
            for p in ps:
                M=g.globs({a:p})[n]@np.linalg.inv(g.rest[n]);u,_,v=np.linalg.svd(M[:3,:3]);R=C@(u@v)@C.T
                D.append((R,X((M@np.append(g.rest[n][:3,3],1))[:3])-c))
            cache[gi,a,n]=D
        D=cache[gi,a,n];cen=f'<center><x-m>{c[0]:.4f}</x-m><y-m>{c[1]:.4f}</y-m><z-m>{c[2]:.4f}</z-m></center>'
        ax=lambda v:f'<axis><x>{v[0]:.5f}</x><y>{v[1]:.5f}</y><z>{v[2]:.5f}</z></axis>'
        if 'spin' in d:
            v=rotvec(D[1][0]@D[0][0].T);v/=np.linalg.norm(v)
            return [f' <animation><type>spin</type>{on(l)}<property>{d["prop"] if "prop" in d else d["spin"]}</property><factor>{d["f"]}</factor>{ax(v)}{cen}</animation>']
        pv=(ps-d['b'])/d['a'];o=np.argsort(pv);pr=f'<property>{d["prop"]}</property>'
        dd=np.array([x[1] for x in D])
        for i in range(3):
            if np.ptp(dd[:,i])>.002 or abs(dd[:,i]).max()>.002:r.append(f' <animation><type>translate</type>{on(l)}{pr}{tab(pv[o],dd[o,i])}{ax(np.eye(3)[i])}</animation>')
        rv=np.array([rotvec(x[0]) for x in D]);nn=np.linalg.norm(rv,axis=1)
        if nn.max()>.002:
            v=rv[nn.argmax()]/nn.max();al=rv@v;off=np.linalg.norm(rv-np.outer(al,v),axis=1).max()
            if off<.01:r.append(f' <animation><type>rotate</type>{on(l)}{pr}{tab(pv[o],np.degrees(np.unwrap(al))[o])}{ax(v)}{cen}</animation>')
            else:
                eul+=1;e=np.array([[np.arctan2(R[1,0],R[0,0]),-np.arcsin(np.clip(R[2,0],-1,1)),np.arctan2(R[2,1],R[2,2])] for R,_ in D]);e=np.degrees(np.unwrap(e,axis=0))
                for i,v in enumerate(np.eye(3)[::-1]):
                    if abs(e[:,i]).max()>.05:r.append(f' <animation><type>rotate</type>{on(l)}{pr}{tab(pv[o],e[o,i])}{ax(v)}{cen}</animation>')
        return r
    for k,l in nob.items():
        for gi,a,n in k:A+=anim(l,gi,a,n)       # outermost motion first
    for (nrm,bl),l in eff.items():
        # no normal maps: they switch off the sun light in the ALS model shader
        A.append(f' <effect><inherits-from>Aircraft/A380X/Models/Effects/{"glass" if bl else "interior" if name=="cockpit" else "skin"}</inherits-from>'+on(l)+'</effect>')
    if name=='cockpit':
        em=lambda l,p,c=(1,1,1):A.append(' <animation><type>material</type>'+on(l)+'<emission>'+''.join(f'<{q}>{v}</{q}>' for q,v in zip(('red','green','blue'),c))+f'<factor-prop>/sim/model/a380x/light/{p}</factor-prop></emission></animation>')
        fl=defaultdict(list)
        for m in meta:
            if not SCREEN.match(m[0]) and m[2].get('alphaMode')!='BLEND':fl[flood(m[2].get('name',''))].append(m[0])
        for p,l in sorted(fl.items()):em(l,p)
        for a,p in((0,'integ'),(1,'fcu')):                 # legends: white texture, warm backlight
            l=[m[0] for m in meta if lit[m[0]][0]==a and m[2].get('alphaMode')=='BLEND']
            if l:em(l,p,(1,.96,.8))
        for (a,t),l in sorted(litm.items()):               # knobs and keys: FlyByWire emissive texture as light map
            A.append(' <effect><inherits-from>Aircraft/A380X/Models/Effects/interior</inherits-from><parameters><lightmap-enabled type="int">1</lightmap-enabled><lightmap-factor type="float" n="0"><use>/sim/model/a380x/light/'+ALIGHT[a]+f'</use></lightmap-factor><texture n="3"><type>2d</type><image>Aircraft/A380X/Models/Textures/{t.replace("mip_knob01_emis.dds","mip_knob01_emis_white.png")}</image><filter>linear-mipmap-linear</filter><wrap-s>repeat</wrap-s><wrap-t>repeat</wrap-t></texture></parameters>'+on(l)+'</effect>')
    A.append('</PropertyList>');open(f'{out}/{name}.xml','w').write('\n'.join(A)+'\n')
    print(f'{name}: {len(objs)} objects, {tris} tris, {len(nob)} moving groups, euler {eul}, {os.path.getsize(f"{out}/{name}.ac")/1e6:.0f} MB, missing anims {miss}')
if __name__=='__main__':main(*sys.argv[1:4])
