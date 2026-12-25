"""fast headless JSBSim checks. usage: jsbtest.py workdir"""
import sys,os,shutil,subprocess,csv,concurrent.futures as cf
w=sys.argv[1];here=os.path.dirname(os.path.abspath(__file__));ac=os.environ.get('A380_DIR') or os.path.join(here,'../A380X')
PR=['velocities/mach','velocities/vc-kts','position/h-sl-ft','velocities/h-dot-fps','attitude/theta-deg','attitude/phi-deg','aero/alpha-deg','fbw/ths-state','fcs/elevator-pos-rad','propulsion/engine[1]/thrust-lbs','inertia/weight-lbs','inertia/cg-x-in','accelerations/Nz','velocities/p-rad_sec','position/h-agl-ft','propulsion/engine[1]/n1','fcs/flap-pos-norm','aero/qbar-psf','gear/unit[0]/compression-ft','gear/unit[1]/compression-ft','gear/unit[3]/compression-ft','velocities/vg-fps','attitude/psi-deg','velocities/v-fps','gear/unit[0]/side_force-lbs','gear/unit[1]/side_force-lbs','gear/unit[3]/side_force-lbs','fcs/rudder-pos-rad','forces/fwx-aero-lbs','forces/fwz-aero-lbs','fcs/aileron-pos-rad','gear/gear-pos-norm','fcs/slat-lever-norm','fcs/throttle-pos-norm[1]','fcs/flap-lift']
thr=lambda t:{f'fcs/throttle-cmd-norm[{i}]':t for i in range(4)}
up={'gear/gear-cmd-norm':0,'gear/gear-pos-norm':0}
SC={'slow':('<altitude unit="FT">6000</altitude><vc unit="KTS">165</vc><theta unit="DEG">0</theta>',90,[(0,{**thr(0),**up}),(35,thr(1))]),
'aft':('<altitude unit="FT">5000</altitude><vc unit="KTS">145</vc><theta unit="DEG">4</theta>',60,[(0,{**thr(.45),'fcs/flap-cmd-norm':1,'fcs/flap-pos-norm':1,'fcs/slat-lever-norm':1,'gear/gear-cmd-norm':1,'gear/gear-pos-norm':1}),(8,{'fcs/elevator-cmd-norm':-1}),(40,{**thr(1),'fcs/elevator-cmd-norm':0})]),
'cruise':('<altitude unit="FT">35000</altitude><mach>0.85</mach><theta unit="DEG">2.5</theta>',120,[(0,{**thr(.8),**up}),(40,{'fcs/elevator-cmd-norm':-.3}),(44,{'fcs/elevator-cmd-norm':0}),(70,{'fcs/aileron-cmd-norm':.5}),(74,{'fcs/aileron-cmd-norm':0})]),
'approach':('<altitude unit="FT">3000</altitude><vc unit="KTS">145</vc><theta unit="DEG">4</theta>',90,[(0,{**thr(.45),'fcs/flap-cmd-norm':1,'fcs/flap-pos-norm':1,'fcs/slat-lever-norm':1,'gear/gear-cmd-norm':1,'gear/gear-pos-norm':1}),(40,{'fcs/aileron-cmd-norm':.5}),(44,{'fcs/aileron-cmd-norm':0}),(60,{'fcs/elevator-cmd-norm':-1})]),
'takeoff':('<altitude unit="FT">15.2</altitude><ubody unit="FT/SEC">0</ubody><theta unit="DEG">0</theta>',110,[(0,{**thr(0),'fcs/flap-cmd-norm':.6,'fcs/flap-pos-norm':.6,'fcs/slat-lever-norm':.6,'gear/gear-cmd-norm':1,'gear/gear-pos-norm':1,'/controls/gear/brake-left':1,'/controls/gear/brake-right':1}),(12,{**thr(1),'/controls/gear/brake-left':0,'/controls/gear/brake-right':0}),('velocities/vc-kts ge 150',{'fcs/elevator-cmd-norm':-.45}),('position/h-agl-ft ge 60',{'fcs/elevator-cmd-norm':0,'gear/gear-cmd-norm':0})])}
_dn={'fcs/flap-cmd-norm':1,'fcs/flap-pos-norm':1,'fcs/slat-lever-norm':1,'gear/gear-cmd-norm':1,'gear/gear-pos-norm':1,'fcs/speedbrake-cmd-norm':1}
_br={'/controls/gear/brake-left':.5,'/controls/gear/brake-right':.5}
_rv={**{f'propulsion/engine[{i}]/reverser-angle-rad':2.2 for i in(1,2)},**thr(.5)}
_w={'atmosphere/wind-east-fps':8}
for k,x in(('roll_n',{}),('roll_b',_br),('roll_r',_rv),('roll_w',_w),('roll_bw',{**_br,**_w}),('roll_brw',{**_br,**_rv,**_w})):
    SC[k]=('<altitude unit="FT">18.3</altitude><ubody unit="FT/SEC">225</ubody><theta unit="DEG">-0.4</theta><psi unit="DEG">0</psi>',40,[(0,{**thr(0),**_dn}),(1,x)])
_a=SC['approach'][0]
_all=lambda v,*k:{f'fbw/auth-{q}':v for q in k}
SC['hyd_one']=(_a,90,[(0,{**thr(.45),**{k:.4 if 'gear' not in k else 0 for k in _dn if 'speed' not in k},'gear/gear-pos-norm':0,'gear/gear-cmd-norm':0}),(5,{**_all(.5,'elev','ail','rud','flap','slat'),'fcs/flap-cmd-norm':.8}),(40,{'fcs/aileron-cmd-norm':.5}),(44,{'fcs/aileron-cmd-norm':0}),(60,{'gear/gear-cmd-norm':1})])
SC['hyd_none']=(_a,90,[(0,{**thr(.45),'fcs/flap-cmd-norm':.4,'fcs/flap-pos-norm':.4,'fcs/slat-lever-norm':.4,'gear/gear-cmd-norm':0,'gear/gear-pos-norm':0}),(5,{**_all(0,'flap','gear','ths','spl','nws'),**_all(.5,'elev','ail','rud'),'fcs/flap-cmd-norm':1,'gear/gear-cmd-norm':1}),(40,{'fcs/aileron-cmd-norm':.5}),(44,{'fcs/aileron-cmd-norm':0}),(50,{'fbw/gear-grv':1})])
SC['flex']=(SC['takeoff'][0],110,[(t,({**e,'fbw/flex-on':1,'fbw/flex-pos':.9} if t==0 else ({k:(.9 if 'thr' in k else v) for k,v in e.items()} if t==12 else e))) for t,e in SC['takeoff'][2]])
def run(n):
    ic,T,ev=SC[n];d=f'{w}/jt_{n}';shutil.rmtree(d,ignore_errors=True)
    for x in('aircraft/A380X','engine','systems'):os.makedirs(f'{d}/{x}')
    s=open(f'{ac}/A380X.xml').read().replace('<channel name="Pitch">',''.join(f'<property value="0">/controls/gear/brake-{k}</property>' for k in('left','right','parking'))+'<channel name="Pitch">',1).replace('</fdm_config>',f'<output name="o.csv" type="CSV" rate="2">'+''.join(f'<property>{p}</property>' for p in PR)+'</output></fdm_config>');open(f'{d}/aircraft/A380X/A380X.xml','w').write(s)
    for f in('Trent972','direct'):shutil.copy(f'{ac}/Engines/{f}.xml',f'{d}/engine')
    open(f'{d}/aircraft/A380X/i.xml','w').write(f'<?xml version="1.0"?><initialize name="i"><latitude unit="DEG">50</latitude><longitude unit="DEG">8</longitude>{ic}<running>-1</running></initialize>')
    e=''.join(f'<event name="e{i}"><condition>{c if isinstance(c,str) else f"simulation/sim-time-sec ge {c}"}</condition>'+''.join(f'<set name="{k}" value="{v}"/>' for k,v in q.items())+'</event>' for i,(c,q) in enumerate(ev))
    open(f'{d}/s.xml','w').write(f'<?xml version="1.0"?><runscript name="s"><use aircraft="A380X" initialize="i"/><run start="0" end="{T}" dt="0.0083333">{e}</run></runscript>')
    r=subprocess.run([r'C:\Program Files\FlightGear 2024.1\bin\JSBSim.exe',f'--root={d}/','--script=s.xml'],cwd=d,capture_output=True,text=True,timeout=55)
    o=f'== {n} rc {r.returncode}\n'
    if not os.path.exists(f'{d}/o.csv'):return o+r.stdout[-700:]+r.stderr[-300:]
    R=list(csv.reader(open(f'{d}/o.csv')));H=[h.strip().split('/')[-1][:11] for h in R[0]];st=max(1,len(R)//24);o+=' '.join(f'{h:>11}' for h in H)+'\n'
    for x in R[1::st]:o+=' '.join(f'{float(v):11.3f}' if abs(float(v))<1e5 else f'{float(v):11.0f}' for v in x)+'\n'
    return o
with cf.ThreadPoolExecutor(5) as p:
    for o in p.map(run,sys.argv[2:] or SC):print(o)
