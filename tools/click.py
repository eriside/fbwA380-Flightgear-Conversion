"""Click zones (invisible boxes) + exterior light points.  usage: click.py rawdir"""
import sys,numpy as np
from gl import G
P='../A380X/Models/'
g=G(sys.argv[1]+'/attachments/flybywire/Part_Interior_Cockpit/model/A380_COCKPIT_LOD00.gltf')
def box(*names):
    q=[]
    for i,n in enumerate(g.N):
        if 'mesh' in n and n.get('name') in names:
            for m,p,*r in g.prims(i):q.append(np.stack([-p[:,2],-p[:,0],p[:,1]],1))
    a=np.concatenate(q);return a.min(0)-.0015,a.max(0)+.0015
N=lambda s:('nasal',s)
def knob(prop,step,big=None,wrap=None,lo=None,hi=None):
    r=[]
    for b,s in((3,1),(4,-1)):r.append((b,f"a380x.adj('{prop}',{s*step},{'nil' if lo is None else lo},{'nil' if hi is None else hi},{wrap or 'nil'});"))
    return r
AS='/autopilot/settings/'
Z={ # name: (nodes, [(button,script)], tooltip)
'spd':(('KNOB_FCU_SPEED',),[(3,'a380x_du.spdTurn(1);'),(4,'a380x_du.spdTurn(-1);'),(0,'a380x_du.spdMan();'),(1,'a380x_du.spdPull();')]),
'hdg':(('KNOB_FCU_HDG',),knob(AS+'heading-bug-deg',1,wrap=360)+[(0,"a380x.lat('true-heading-hold');"),(1,"a380x.lat('dg-heading-hold');")]),
'alt':(('KNOB_FCU_ALT',),[(3,"a380x.alt(1);"),(4,"a380x.alt(-1);"),(0,"a380x_du.altEng(1);"),(1,"a380x_du.altEng(0);")]),'altsel':(('KNOB_FCU_SELECTOR_ALT',),[(0,"a380x.altstep();")]),
'vs':(('KNOB_FCU_UPDN',),knob(AS+'vertical-speed-fpm',100,lo=-6000,hi=6000)+[(0,"a380x.vert('vertical-speed-hold');")]),
'ap1':(('PUSH_FCU_AP1',),[(0,"a380x.apToggle();")]),'ap2':(('PUSH_FCU_AP2',),[(0,"a380x.apToggle();")]),
'athr':(('PUSH_FCU_ATHR',),[(0,"a380x.athr();")]),'loc':(('PUSH_FCU_LOC',),[(0,"a380x.lat('nav1-hold');")]),'appr':(('PUSH_FCU_APPR',),[(0,"a380x.appr();")]),
'baroL':(('KNOB_EFIS_CS_BARO1','KNOB_EFIS_CS_BARO2'),[(3,"a380x.baro(1);"),(4,"a380x.baro(-1);"),(0,"a380x.baro(0);")]),
'baroR':(('KNOB_EFIS_FO_BARO1','KNOB_EFIS_FO_BARO2'),[(3,"a380x.baro(1);"),(4,"a380x.baro(-1);"),(0,"a380x.baro(0);")]),
'rngL':(('KNOB_EFIS_CS_RANGE',),[(0,"a380x.rng(0,1);"),(3,"a380x.rng(0,1);"),(1,"a380x.rng(0,-1);"),(4,"a380x.rng(0,-1);")]),
'rngR':(('KNOB_EFIS_FO_RANGE',),[(0,"a380x.rng(1,1);"),(3,"a380x.rng(1,1);"),(1,"a380x.rng(1,-1);"),(4,"a380x.rng(1,-1);")]),
'gear':(('Plane.131','LEVER_LANDINGGEAR'),[(0,"controls.gearDown(getprop('/controls/gear/gear-down') ? -1 : 1);")]),
'flap':(('LEVER_FLAPS','LEVER_FLAPS_LOCK_Cylinder.001'),[(0,"controls.flapsDown(1);"),(4,"controls.flapsDown(1);"),(1,"controls.flapsDown(-1);"),(3,"controls.flapsDown(-1);")]),
'sbrk':(('LEVER_SPEEDBRAKE',),[(b,f"a380x_du.sbLever({s});") for b,s in((0,.25),(4,.25),(1,-.25),(3,-.25))]),
'pbrk':(('LEVER_PARKINGBRAKE',),[(0,"setprop('/controls/gear/brake-parking', !getprop('/controls/gear/brake-parking'));")]),
**{f'eng{i+1}':((f'SWITCH_ENGINES_ENG{i+1}',),[(0,f"a380x.master({i});")]) for i in range(4)},
**{k:((n,),[(0,f"a380x.tog('/controls/lighting/{p}');")]) for k,n,p in(('stb','SWITCH_OVHD_EXTLT_STROBE','strobe'),('nav','SWITCH_OVHD_EXTLT_NAVLOGO','nav-lights'),('bcn','SWITCH_OVHD_EXTLT_BEACON','beacon'),('lnd','SWITCH_OVHD_EXTLT_LANDL','landing-lights'),('nos','SWITCH_OVHD_EXTLT_NOSE','taxi-light'),('rwy','SWITCH_OVHD_EXTLT_RWY','turn-off-lights'),('wng','SWITCH_OVHD_EXTLT_WING','wing-lights'),('lgo','SWITCH_OVHD_EXTLT_LOGO','logo-lights'))}}
NM={n.get('name','') for n in g.N}
def key(z,base,script,extra=()):
    n=tuple(x for x in(base,base+'_SEQ1')if x in NM)
    if n:Z[z]=(n,[(0,script)]+list(extra))
    else:print('missing',base)
for i in(1,2,3):
    for k in list('0123456789')+'CLR UP DOWN ADK1 ADK2 ADK3 LSK1 LSK2 LSK3 MSG_CLR RST VHF HF TEL SQWK MENU NAV VHF1 VHF2 VHF3'.split():key(f'rmp{i}.{k}',f'PUSH_RMP_{i}_{k}',f"a380x_du.rmpKey({i},'{k}');")
    for k in(1,2,3):key(f'rmp{i}.vol{k}',f'KNOB_RMP_{i}_VHF{k}',f'a380x_du.rmpVol({i},{k-1},0);',((3,f'a380x_du.rmpVol({i},{k-1},.05);'),(4,f'a380x_du.rmpVol({i},{k-1},-.05);')))
for s,c in enumerate('LR'):
    for k in list('ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789')+'DOT SLASH SP PLUSMINUS BACKSPACE ENT ESC ESC2 CLRINFO UP DOWN LEFT RIGHT FPLN DIR PERF INIT NAVAID DEST SECINDEX SURV ATCCOM MAILBOX'.split():key(f'kccu{c}.{k}',f'PUSH_KCCU{c}_{k}',f"a380x_du.kccu({s},'{k}');")
key('atcL','PUSH_GLARESHIELD_CS_ATCMSG','a380x_du.atcMsg();');key('atcR','PUSH_GLARESHIELD_FO_ATCMSG','a380x_du.atcMsg();')
# overhead: push buttons from the table in systems.nas, knobs, ECAM control panel
import re
for k,n,_,_ in re.findall(r'\["(\w+)","(\w+)","([anmf])",([01])\]',open('../A380X/Nasal/systems.nas',encoding='utf-8').read()):key('ov.'+k,'PUSH_OVHD_'+n,f"a380x_du.pb('{k}');")
def kn(z,node,k,st,lo,hi):
    if node in NM:Z['kn.'+z]=((node,),[(0,f"a380x_du.knob('{k}',{st},{lo},{hi});"),(1,f"a380x_du.knob('{k}',-{st},{lo},{hi});"),(3,f"a380x_du.knob('{k}',{st},{lo},{hi});"),(4,f"a380x_du.knob('{k}',-{st},{lo},{hi});")])
    else:print('missing',node)
for a in[('engmode','KNOB_ENGINES_MODE','engmode',1,0,2),('xbl','KNOB_OVHD_AIRCOND_XBLEED','xbleed',1,0,2),('pf','KNOB_OVHD_AIRCOND_PACKFLOW','packflow',1,0,2),('tck','KNOB_OVHD_AIRCOND_COCKPIT','tckpt',.1,0,1),('tcb','KNOB_OVHD_AIRCOND_FWDCABIN','tcab',.1,0,1),('tcr','KNOB_OVHD_AIRCOND_FWDCARGO','tcrg',.1,0,1),('tbu','KNOB_OVHD_AIRCOND_BULK','tbulk',.1,0,1),('ldg','KNOB_OVHD_CABINPRESS_LDGELEV','ldgelev',500,0,14000),('bat','KNOB_OVHD_BAT','battsel',1,0,4),('ir1','KNOB_OVHD_ADIRS_1','ir1',1,0,2),('ir2','KNOB_OVHD_ADIRS_2','ir2',1,0,2),('ir3','KNOB_OVHD_ADIRS_3','ir3',1,0,2),('ann','SWITCH_OVHD_INTLT_ANNLT','annlt',1,0,2),('sgn','SWITCH_OVHD_INTLT_SEATBELT','signs',1,0,2),('nsm','SWITCH_OVHD_INTLT_NOSMOKING','nosmk',1,0,2),('exl','SWITCH_OVHD_INTLT_EMEREXIT','exit',1,0,2),('vsc','SWITCH_OVHD_CABINPRESS_MANVSCTL','vsctl',1,0,2)]:kn(*a)
for k,n in dict(eng='ENG',apu='APU',bleed='BLEED',cond='COND',press='PRESS',door='DOOR',elac='ELAC',eldc='ELDC',fuel='FUEL',wheel='WHEEL',hyd='HYD',fctl='FCTL',cb='CB',sts='STS').items():key('ecp.'+k,'PUSH_ECAM_'+n,f"a380x_du.ecpPage('{k}');")
for z,n,k in(('lin','LIGHTING_Knob_Panel','integ'),('lfm','LIGHTING_Knob_Glareshield','fldmip'),('lfp','LIGHTING_Knob_Pedestal','fldped'),('lam','LIGHTING_Knob_Ambient','amb'),('lfc','LIGHTING_Knob_Glareshield_3','fcu')):kn(z,n,k,.1,0,1)
Z['kn.sto']=(('SWITCH_OVHD_INTLT_STORM',),[(0,"setprop('/sim/model/a380x/kn/storm', !getprop('/sim/model/a380x/kn/storm'));")])
key('ecp.all','PUSH_ECAM_ALL','a380x_du.ecpAll();');key('ecp.more','PUSH_ECAM_MORE','a380x_du.ecpMore();')
for k,n in dict(clr='CLR_LH',clr2='CLR_RH',chk='CHECK_LH',chk2='CHECK_RH',up='UP',down='DOWN',cl='CL',abn='ABNPROC',rcl='RCL',rcll='RCLLAST',emer='EMERCANC',conf='TOCONF').items():key('ecp.'+k,'PUSH_ECAM_'+n,f"a380x_du.ecpKey('{k.rstrip('2')}');")
for c in('CS','FO'):
    key('mw'+c,f'PUSH_GLARESHIELD_{c}_MASTERWARN','a380x_du.masterAck(1);');key('mc'+c,f'PUSH_GLARESHIELD_{c}_MASTERCAUT','a380x_du.masterAck(0);')
key('gsm','PUSH_SURV_GS_MODE',"a380x_du.gpTog('GS');");key('tao','PUSH_SURV_TCAS_TAONLY',"var p = '/sim/model/a380x/xpdr/tcas'; setprop(p, getprop(p) == 1 ? 0 : 1); a380x_du.xpdrSet();");key('rto','PUSH_RTO_ARM',"a380x_du.autobrk('rto');");Z['abk']=(('KNOB_SWITCHING_BRK',),[(b,f'a380x_du.autobrkKnob({d});') for b,d in((0,1),(3,1),(1,-1),(4,-1))])
for s,c in enumerate(('CS','FO')):
    Z[f'rose{s}']=((f'KNOB_EFIS_{c}_ROSE',),[(0,f'a380x_du.efisMode({s},1);'),(3,f'a380x_du.efisMode({s},1);'),(1,f'a380x_du.efisMode({s},-1);'),(4,f'a380x_du.efisMode({s},-1);')])
    for f in'CSTR WPT VORD NDB ARPT VV LS TRAF WX TERR'.split():key(f'ef{c}.{f}',f'PUSH_EFIS_{c}_{f}',f"a380x_du.efisBtn({s},'{f}');")
for s,c in enumerate(('CS','FO')):
    for i,f in((1,'VOR'),(2,'ADF')):key(f'ef{c}.{f}',f'PUSH_EFIS_{c}_{f}',f"a380x_du.navBtn({s},{i});")
key('fcu.fd','PUSH_FCU_FD','a380x_du.fdBtn();')
IX={}
for i,n in enumerate(g.N):
    if 'mesh' in n:IX.setdefault(n.get('name'),[]).append(i)
def box(*names):
    a=np.concatenate([np.stack([-p[:,2],-p[:,0],p[:,1]],1) for n in names for i in IX.get(n,[]) for m,p,*r in g.prims(i)]);return a.min(0)-.0015,a.max(0)+.0015
def cube(n,a,b):
    V=[(x,y,z) for x in(a[0],b[0]) for y in(a[1],b[1]) for z in(a[2],b[2])];F=[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]
    return f'OBJECT poly\nname "{n}"\nnumvert 8\n'+''.join(f'{x:.4f} {z:.4f} {-y:.4f}\n' for x,y,z in V)+'numsurf 6\n'+''.join('SURF 0x20\nmat 0\nrefs 4\n'+''.join(f'{i} 0 0\n' for i in f) for f in F)+'kids 0\n'
O=[];X=['<?xml version="1.0"?>','<PropertyList>',' <path>click.ac</path>']
for k,(nodes,acts) in Z.items():
    a,b=box(*nodes)
    if k in('flap','sbrk','gear'):a-=.012;b+=.012
    O.append(cube('c.'+k,a,b))
    X.append(f' <animation><type>pick</type><object-name>c.{k}</object-name>'+''.join(f'<action><button>{n}</button><repeatable type="bool">{"true" if n>2 else "false"}</repeatable><binding><command>nasal</command><script>{s}</script></binding></action>' for n,s in acts)+'</animation>')
X.append('</PropertyList>');open(P+'click.xml','w').write('\n'.join(X)+'\n')
open(P+'click.ac','w').write('AC3Db\nMATERIAL "hot" rgb 0 0 0 amb 0 0 0 emis 0 0 0 spec 0 0 0 shi 0 trans 1\nOBJECT world\n'+f'kids {len(O)}\n'+''.join(O));print(len(O),'click zones')
