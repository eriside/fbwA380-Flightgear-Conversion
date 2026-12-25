"""JSBSim FDM for the A380-842; geometry, mass, lift curve, drag, tanks, thrust from FBW flight_model.cfg/engines.cfg (GPLv3).
Damping/stability derivatives and flap increments are estimates (MSFS computes them internally from geometry)."""
import json
O='../A380X/';I=12
loc=lambda n,x,y,z:f'<location name="{n}" unit="IN"><x>{-x*I:.1f}</x><y>{y*I:.1f}</y><z>{z*I:.1f}</z></location>'
L=lambda x,y,z:f'<location unit="IN"><x>{-x*I:.1f}</x><y>{y*I:.1f}</y><z>{z*I:.1f}</z></location>'
gear=[('Nose',99.15,0,-14.6,330000,60000,70,'NONE'),('Body L',-5.7,-11.5,-15.75,250000,70000,0,'LEFT'),('Body R',-5.7,11.5,-15.75,250000,70000,0,'RIGHT'),('Wing L',5.7,-20.5,-15.63,250000,70000,0,'LEFT'),('Wing R',5.7,20.5,-15.63,250000,70000,0,'RIGHT')]
g=''.join(f'<contact type="BOGEY" name="{n}">{L(x,y,z)}<static_friction>0.8</static_friction><dynamic_friction>0.55</dynamic_friction><rolling_friction>0.012</rolling_friction><spring_coeff unit="LBS/FT">{k}</spring_coeff><damping_coeff unit="LBS/FT/SEC">{d}</damping_coeff><max_steer unit="DEG">{s}</max_steer><brake_group>{b}</brake_group><retractable>1</retractable></contact>\n' for n,x,y,z,k,d,s,b in gear)
for n,x,y,z in[('Tail',-72.4,0,0),('Belly',0,0,-7.9),('Nose lower',88.4,0,-5.3),('Tip L',-45,-130,11),('Tip R',-45,130,11),('Eng1',5,-84,-8),('Eng2',30,-48.6,-10.2),('Eng3',30,48.6,-10.2),('Eng4',5,84,-8)]:
    g+=f'<contact type="STRUCTURE" name="{n}">{L(x,y,z)}<static_friction>0.5</static_friction><dynamic_friction>0.4</dynamic_friction><spring_coeff unit="LBS/FT">200000</spring_coeff><damping_coeff unit="LBS/FT/SEC">60000</damping_coeff></contact>\n'
T=[('Left Outer',-25,-100,8.5,2731.5),('Feed 1',-7.45,-71,7.3,7299.6),('Left Mid',7.1,-45.9,5.9,9632),('Left Inner',16.5,-24.7,3.2,12189.4),('Feed 2',27.3,-18.4,1,7753.2),('Feed 3',27.3,18.4,1,7753.2),('Right Inner',16.5,24.7,3.2,12189.4),('Right Mid',7.1,45.9,5.9,9632),('Feed 4',-7.45,71,7.3,7299.6),('Right Outer',-25,100,8.5,2731.5),('Trim',-87.14,0,12.1,6260.3)]
E=[(-10,-84,-1.5,1),(15,-47.5,-4,4),(15,47.5,-4,5),(-10,84,-1.5,8)]
pr=''.join(f'<engine file="Trent972"><feed>{f}</feed><thruster file="direct">{L(x,y,z)}<orient unit="DEG"><pitch>0</pitch><roll>0</roll><yaw>0</yaw></orient></thruster></engine>\n' for x,y,z,f in E)
pr+=''.join(f'<tank type="FUEL" number="{i}"><!-- {n} -->{L(x,y,z)}<capacity unit="LBS">{c*6.7:.0f}</capacity><contents unit="LBS">{c*6.7*(.35 if n!="Trim" else 0):.0f}</contents><density unit="LBS/GAL">6.7</density><priority>{1 if "Feed" in n else 2}</priority></tank>\n' for i,(n,x,y,z,c) in enumerate(T))
P=[('Main deck fwd',10370,75.7,7.1),('Main deck mid 1',24444,30.6,7.1),('Main deck mid 2',22963,-11.1,7.1),('Main deck aft',15185,-46.9,7.1),('Upper deck fwd',2593,60.8,15.6),('Upper deck mid',10741,11.7,15.6),('Upper deck aft',3334,-29.3,15.6),('Cargo fwd',20000,67.4,-.95),('Cargo aft',15000,-18.5,-.95),('Bulk',2000,-52.9,-.71)]
pm=''.join(f'<pointmass name="{n}"><weight unit="LBS">{w}</weight>{loc("POINTMASS",x,0,z)}</pointmass>\n' for n,w,x,z in P)
Q='<property>aero/qbar-psf</property><property>metrics/Sw-sqft</property>'
def f(n,*a):return f'<function name="aero/coefficient/{n}"><product>{Q}'+''.join(f'<property>{x}</property>' if isinstance(x,str) and x[0]!='<' else (x if isinstance(x,str) else f'<value>{x}</value>') for x in a)+'</product></function>\n'
def tb(p,rows):return f'<table><independentVar lookup="row">{p}</independentVar><tableData>\n'+'\n'.join(f'{a} {b}' for a,b in rows)+'\n</tableData></table>'
c='metrics/cbarw-ft';b='metrics/bw-ft';c2='aero/ci2vel';b2='aero/bi2vel';al='aero/alpha-rad';be='aero/beta-rad'
FL='fcs/flap-lift';FD='fcs/flap-drag';SP='fcs/spoiler-eff'
aero=f'''<aerodynamics>
<function name="aero/CL-total"><sum>{tb(al,[(-1.57,0),(-.35,-.9),(-.2,-.95),(0,.095),(.139,.95),(.2,1.24),(.314,1.6),(.36,1.7),(.5,1.2),(1.57,0)])}<product><value>1.0</value><property>{FL}</property></product><product><value>-0.35</value><property>{SP}</property></product></sum></function>
<function name="aero/kge"><table><independentVar lookup="row">aero/h_b-mac-ft</independentVar><tableData>
0 0.55
0.1 0.62
0.2 0.72
0.4 0.85
0.7 0.95
1.1 1.0
</tableData></table></function>
<axis name="LIFT">{f('CLwb','aero/CL-total')}{f('CLq',5.5,'velocities/q-aero-rad_sec',c2)}{f('CLde',.25,'fcs/elevator-pos-rad')}{f('CLih',.5,'fcs/ths-rad')}</axis>
<axis name="DRAG">{f('CD0',.01906)}
<function name="aero/coefficient/CDi"><product>{Q}<property>aero/kge</property><value>0.0539</value><pow><difference><property>aero/CL-total</property><sum><value>0.125</value><product><value>0.275</value><property>{FL}</property></product></sum></difference><value>2</value></pow></product></function>
{f('CDmach',tb('velocities/mach',[(0,0),(.82,0),(.85,.0008),(.89,.004),(.93,.014),(.97,.035),(1.1,.08)]))}{f('CDflap',.095,FD)}{f('CDgear',.014,'gear/gear-pos-norm')}{f('CDsb',.045,SP)}{f('CDbeta',.3,'aero/mag-beta-rad','aero/mag-beta-rad')}</axis>
<axis name="SIDE">{f('CYb',-.8,be)}{f('CYdr',.2,'fcs/rudder-pos-rad')}</axis>
<axis name="ROLL">{f('Clb',b,-.12,be)}{f('Clp',b,b2,-.42,'velocities/p-aero-rad_sec')}{f('Clr',b,b2,.15,'velocities/r-aero-rad_sec')}{f('Clda',b,.09,'fcs/aileron-pos-rad')}{f('Cldr',b,.01,'fcs/rudder-pos-rad')}</axis>
<axis name="PITCH">{f('Cma',c,-.3,al)}{f('Cmq',c,c2,-24,'velocities/q-aero-rad_sec')}{f('Cmadot',c,c2,-7,'aero/alphadot-rad_sec')}{f('Cmde',c,-1.2,'fcs/elevator-pos-rad')}{f('Cmih',c,-2.1,'fcs/ths-rad')}{f('Cmflap',c,-.06,FL)}{f('Cmsb',c,.04,SP)}</axis>
<axis name="YAW">{f('Cnb',b,.15,be)}{f('Cnr',b,b2,-.22,'velocities/r-aero-rad_sec')}{f('Cnp',b,b2,-.03,'velocities/p-aero-rad_sec')}{f('Cndr',b,-.1,'fcs/rudder-pos-rad')}{f('Cnda',b,-.003,'fcs/aileron-pos-rad')}</axis>
</aerodynamics>'''
kin=lambda n,i,o,pos:f'<kinematic name="{n}"><input>{i}</input><traverse>'+''.join(f'<setting><position>{p}</position><time>{t}</time></setting>' for p,t in pos)+f'</traverse><output>{o}</output></kinematic>\n'
ftab=lambda n,i,o,r:f'<fcs_function name="{n}"><function>{tb(i,r)}</function><output>{o}</output></fcs_function>\n'
FX=lambda i:f"""<sum><product><difference><value>1</value><property>fbw/flex-on</property></difference><property>fcs/throttle-cmd-norm[{i}]</property></product><product><property>fbw/flex-on</property><max><min><property>fbw/flex-pos</property><product><property>fbw/flex-pos</property><value>1.17647</value><property>fcs/throttle-cmd-norm[{i}]</property></product></min><product><property>fcs/throttle-cmd-norm[{i}]</property><table><independentVar lookup="row">fcs/throttle-cmd-norm[{i}]</independentVar><tableData>
0.955 0
0.98 1
</tableData></table></product></max></product></sum>"""
THR=''.join(f'<fcs_function name="fbw/thr{i}"><function>{FX(i)}</function><output>fcs/throttle-pos-norm[{i}]</output></fcs_function>\n' for i in(1,2))
FT=[(0,0),(.2,6),(.4,8),(.6,8),(.8,8),(1,8)]
def sfc(k):
    p='fcs/flap-pos-norm' if k=='flap' else 'fcs/slat-lever-norm'
    return f'<switch name="fbw/{k}-in"><default value="{p}"/><test logic="OR" value="fcs/flap-cmd-norm">\nfbw/auth-{k} GT 0.9\nsimulation/sim-time-sec LT 1\n</test><test logic="AND" value="fcs/flap-cmd-norm">\nfbw/auth-{k} GT 0.4\nfbw/tick2 EQ 1\n</test></switch>\n'
fcs=f'''<flight_control name="A380 FBW">
<property value="1">fbw/normal-law</property><property value="0">fbw/ap-on</property><property value="0">fbw/ap-bank-cmd-deg</property><property value="0">fbw/ap-vs-cmd-fps</property><property value="0">fbw/ths-deg</property><property value="0">fcs/park-brake</property>
<!-- actuator authority from the hydraulic / electric supply, set by Nasal/hyd.nas: 1 = all actuators, 0 = none -->
<property value="1">fbw/auth-elev</property><property value="1">fbw/auth-ail</property><property value="1">fbw/auth-rud</property><property value="1">fbw/auth-ths</property><property value="1">fbw/auth-flap</property><property value="1">fbw/auth-slat</property><property value="1">fbw/auth-spl</property><property value="1">fbw/auth-gear</property><property value="1">fbw/auth-nws</property><property value="1">fbw/auth-brk</property><property value="0">fbw/gear-grv</property>
<!-- flex / derated take-off: throttle position of the reduced rating, blend 0..1 -->
<property value="1">fbw/flex-pos</property><property value="0">fbw/flex-on</property>
<channel name="Pitch">
<switch name="fbw/air"><default value="1"/><test logic="OR" value="0">
gear/unit[1]/WOW EQ 1
gear/unit[2]/WOW EQ 1
velocities/vc-kts LT 60
</test></switch>
<lag_filter name="fbw/air-blend"><input>fbw/air</input><c1>0.8</c1></lag_filter>
<fcs_function name="fbw/stick-pitch"><function><product><value>-1</value><property>fcs/elevator-cmd-norm</property></product></function><clipto><min>-1</min><max>1</max></clipto></fcs_function>
<fcs_function name="fbw/ap-dnz"><function><product><table><independentVar lookup="row">position/h-agl-ft</independentVar><tableData>
90 0.018
150 0.006
</tableData></table><difference><property>fbw/ap-vs-cmd-fps</property><property>velocities/h-dot-fps</property></difference></product></function><clipto><min>-0.15</min><max>0.15</max></clipto></fcs_function>
<fcs_function name="fbw/man-dnz"><function>{tb('fbw/stick-pitch',[(-1,-1.0),(0,0),(1,1.3)])}</function></fcs_function>
<switch name="fbw/dnz"><default value="fbw/man-dnz"/><test value="fbw/ap-dnz">fbw/ap-on EQ 1</test></switch>
<fcs_function name="fbw/turn-comp"><function><difference><quotient><value>1</value><max><cos><property>attitude/phi-rad</property></cos><value>0.835</value></max></quotient><cos><property>attitude/phi-rad</property></cos></difference></function></fcs_function>
<fcs_function name="fbw/q-cmd"><function><product><quotient><value>32.17</value><max><property>velocities/vt-fps</property><value>150</value></max></quotient><sum><property>fbw/dnz</property><property>fbw/turn-comp</property></sum></product></function></fcs_function>
<fcs_function name="fbw/q-keep"><function><product><quotient><value>32.17</value><max><property>velocities/vt-fps</property><value>150</value></max></quotient><difference><property>accelerations/Nz</property><product><cos><property>attitude/theta-rad</property></cos><cos><property>attitude/phi-rad</property></cos></product></difference></product></function><clipto><min>-0.15</min><max>0.15</max></clipto></fcs_function>
<fcs_function name="fbw/q-tgt"><function><max><sum><product><value>0.9</value><difference><value>-0.07</value><property>aero/alpha-rad</property></difference></product><property>fbw/q-keep</property></sum><min><sum><product><value>0.9</value><difference><value>0.19</value><property>aero/alpha-rad</property></difference></product><property>fbw/q-keep</property></sum><property>fbw/q-cmd</property></min></max></function></fcs_function>
<fcs_function name="fbw/q-err"><function><difference><property>fbw/q-tgt</property><property>velocities/q-rad_sec</property></difference></function></fcs_function>
<fcs_function name="fbw/gain-q"><function><quotient><value>200</value><max><property>aero/qbar-psf</property><value>45</value></max></quotient></function></fcs_function>
<switch name="fbw/int-hold"><default value="0"/><test value="-1">fbw/air EQ 0</test></switch>
<integrator name="fbw/q-int"><input>fbw/q-err</input><c1>1.6</c1><trigger>fbw/int-hold</trigger><clipto><min>-0.25</min><max>0.25</max></clipto></integrator>
<fcs_function name="fbw/elev-air"><function><product><value>-1</value><property>fbw/gain-q</property><sum><product><value>2.0</value><property>fbw/q-err</property></product><property>fbw/q-int</property></sum></product></function><clipto><min>-0.52</min><max>0.35</max></clipto></fcs_function>
<fcs_function name="fbw/elev-gnd"><function><product><value>-0.42</value><property>fbw/stick-pitch</property></product></function></fcs_function>
<fcs_function name="fbw/elev-cmd"><function><sum><product><property>fbw/air-blend</property><property>fbw/elev-air</property></product><product><difference><value>1</value><property>fbw/air-blend</property></difference><property>fbw/elev-gnd</property></product></sum></function><clipto><min>-0.52</min><max>0.35</max></clipto></fcs_function>
<fcs_function name="fbw/elev-act"><function><product><property>fbw/elev-cmd</property><property>fbw/auth-elev</property></product></function></fcs_function>
<actuator name="Elevator"><input>fbw/elev-act</input><lag>12</lag><rate_limit>0.6</rate_limit><output>fcs/elevator-pos-rad</output></actuator>
<fcs_function name="fbw/ths-rate"><function><product><value>0.35</value><property>fbw/air-blend</property><property>fbw/elev-cmd</property><value>57.3</value></product></function><clipto><min>-0.4</min><max>0.4</max></clipto></fcs_function>
<fcs_function name="fbw/ths-gnd"><function><product><difference><value>1</value><property>fbw/air-blend</property></difference><difference><product><value>-10</value><property>fcs/pitch-trim-cmd-norm</property></product><property>fbw/ths-state</property></difference><value>0.3</value></product></function><clipto><min>-0.6</min><max>0.6</max></clipto></fcs_function>
<fcs_function name="fbw/ths-sum"><function><product><property>fbw/auth-ths</property><sum><property>fbw/ths-rate</property><property>fbw/ths-gnd</property></sum></product></function></fcs_function>
<integrator name="fbw/ths-state"><input>fbw/ths-sum</input><c1>1</c1><clipto><min>-10</min><max>2</max></clipto></integrator>
<pure_gain name="fbw/ths-out"><input>fbw/ths-state</input><gain>0.0174533</gain><output>fcs/ths-rad</output></pure_gain>
</channel>
<channel name="Roll">
<fcs_function name="fbw/p-man"><function><sum><product><value>0.262</value><property>fcs/aileron-cmd-norm</property></product><product><value>-0.6</value><max><value>0</value><difference><property>attitude/phi-rad</property><value>0.576</value></difference></max></product><product><value>0.6</value><max><value>0</value><difference><value>-0.576</value><property>attitude/phi-rad</property></difference></max></product></sum></function></fcs_function>
<fcs_function name="fbw/p-ap"><function><product><value>0.5</value><difference><product><value>0.0174533</value><property>fbw/ap-bank-cmd-deg</property></product><property>attitude/phi-rad</property></difference></product></function><clipto><min>-0.087</min><max>0.087</max></clipto></fcs_function>
<switch name="fbw/p-cmd"><default value="fbw/p-man"/><test value="fbw/p-ap">fbw/ap-on EQ 1</test></switch>
<fcs_function name="fbw/p-err"><function><difference><property>fbw/p-cmd</property><property>velocities/p-rad_sec</property></difference></function></fcs_function>
<integrator name="fbw/p-int"><input>fbw/p-err</input><c1>1.0</c1><trigger>fbw/int-hold</trigger><clipto><min>-0.2</min><max>0.2</max></clipto></integrator>
<fcs_function name="fbw/ail-air"><function><product><property>fbw/gain-q</property><sum><product><value>2.2</value><property>fbw/p-err</property></product><product><value>0.9</value><property>fbw/p-cmd</property></product><property>fbw/p-int</property></sum></product></function><clipto><min>-0.52</min><max>0.52</max></clipto></fcs_function>
<fcs_function name="fbw/ail-cmd"><function><sum><product><property>fbw/air-blend</property><property>fbw/ail-air</property></product><product><difference><value>1</value><property>fbw/air-blend</property></difference><value>0.52</value><property>fcs/aileron-cmd-norm</property></product></sum></function><clipto><min>-0.52</min><max>0.52</max></clipto></fcs_function>
<fcs_function name="fbw/ail-act"><function><product><property>fbw/ail-cmd</property><property>fbw/auth-ail</property></product></function></fcs_function>
<actuator name="Aileron"><input>fbw/ail-act</input><lag>12</lag><rate_limit>0.8</rate_limit><output>fcs/aileron-pos-rad</output></actuator>
</channel>
<channel name="RevIdle"><fcs_function name="fbw/thr0"><function><product><sum><product><difference><value>1</value><property>fbw/flex-on</property></difference><property>fcs/throttle-cmd-norm[0]</property></product><product><property>fbw/flex-on</property><max><min><property>fbw/flex-pos</property><product><property>fbw/flex-pos</property><value>1.17647</value><property>fcs/throttle-cmd-norm[0]</property></product></min><product><property>fcs/throttle-cmd-norm[0]</property><table><independentVar lookup="row">fcs/throttle-cmd-norm[0]</independentVar><tableData>
0.955 0
0.98 1
</tableData></table></product></max></product></sum><difference><value>1</value><min><value>1</value><property>propulsion/engine[1]/reverser-angle-rad</property></min></difference></product></function><output>fcs/throttle-pos-norm[0]</output></fcs_function>
<fcs_function name="fbw/thr3"><function><product><sum><product><difference><value>1</value><property>fbw/flex-on</property></difference><property>fcs/throttle-cmd-norm[3]</property></product><product><property>fbw/flex-on</property><max><min><property>fbw/flex-pos</property><product><property>fbw/flex-pos</property><value>1.17647</value><property>fcs/throttle-cmd-norm[3]</property></product></min><product><property>fcs/throttle-cmd-norm[3]</property><table><independentVar lookup="row">fcs/throttle-cmd-norm[3]</independentVar><tableData>
0.955 0
0.98 1
</tableData></table></product></max></product></sum><difference><value>1</value><min><value>1</value><property>propulsion/engine[1]/reverser-angle-rad</property></min></difference></product></function><output>fcs/throttle-pos-norm[3]</output></fcs_function>
{THR}</channel>
<channel name="Yaw">
<fcs_function name="fbw/yaw-cmd"><function><sum><product><value>-0.52</value><property>fcs/rudder-cmd-norm</property><min><value>1</value><quotient><value>70</value><max><property>aero/qbar-psf</property><value>1</value></max></quotient></min></product><product><value>1.2</value><max><property>fbw/air-blend</property><product><value>6</value><difference><value>1</value><property>fbw/air-blend</property></difference><min><value>1</value><quotient><property>velocities/vc-kts</property><value>80</value></quotient></min></product></max><difference><property>velocities/r-rad_sec</property><product><quotient><value>32.17</value><max><property>velocities/vt-fps</property><value>150</value></max></quotient><sin><property>attitude/phi-rad</property></sin></product></difference></product></sum></function><clipto><min>-0.52</min><max>0.52</max></clipto></fcs_function>
<fcs_function name="fbw/rud-act"><function><product><property>fbw/yaw-cmd</property><property>fbw/auth-rud</property></product></function></fcs_function>
<actuator name="Rudder"><input>fbw/rud-act</input><lag>12</lag><rate_limit>0.6</rate_limit><output>fcs/rudder-pos-rad</output></actuator>
<fcs_function name="fbw/nws"><function><product><value>1.2217</value><property>fbw/auth-nws</property><property>fcs/steer-cmd-norm</property>{tb('velocities/vg-fps',[(0,1),(34,.6),(100,.12),(170,.04),(250,0)])}</product></function><output>fcs/steer-pos-rad[0]</output></fcs_function>
</channel>
<channel name="Secondary">
<fcs_function name="fbw/tick2"><function><mod><property>simulation/frame</property><value>2</value></mod></function></fcs_function>
{sfc('flap')}{sfc('slat')}{kin('Flaps','fbw/flap-in','fcs/flap-pos-norm',FT)}{kin('Slats','fbw/slat-in','fcs/slat-lever-norm',FT)}
{ftab('Slat','fcs/slat-lever-norm','fcs/slat-pos',[(0,0),(.2,.87),(.8,1),(1,1)])}
{ftab('FlapVis','fcs/flap-pos-norm','fcs/flap-vis',[(0,0),(.2,0),(.4,.3),(.6,.5),(.8,.72),(1,1)])}
{ftab('SlatLift','fcs/slat-lever-norm','fcs/slat-lift',[(0,0),(.2,.12),(1,.15)])}
{ftab('TeLift','fcs/flap-pos-norm','fcs/te-lift',[(0,0),(.2,0),(.4,.3725),(.6,.565),(.8,.7075),(1,.85)])}
<summer name="FlapLift"><input>fcs/slat-lift</input><input>fcs/te-lift</input><output>fcs/flap-lift</output></summer>
{ftab('SlatDrag','fcs/slat-lever-norm','fcs/slat-drag',[(0,0),(.2,.07),(1,.09)])}
{ftab('TeDrag','fcs/flap-pos-norm','fcs/te-drag',[(0,0),(.2,0),(.4,.185),(.6,.36),(.8,.535),(1,.91)])}
<summer name="FlapDrag"><input>fcs/slat-drag</input><input>fcs/te-drag</input><output>fcs/flap-drag</output></summer>
{kin('Speedbrake','fcs/speedbrake-cmd-norm','fcs/speedbrake-pos-norm',[(0,0),(1,1.8)])}
<fcs_function name="fbw/spl-eff"><function><product><property>fcs/speedbrake-pos-norm</property><property>fbw/auth-spl</property></product></function><output>fcs/spoiler-eff</output></fcs_function>
<switch name="fbw/gear-in"><default value="gear/gear-pos-norm"/><test logic="OR" value="gear/gear-cmd-norm">
fbw/auth-gear GT 0.5
simulation/sim-time-sec LT 1
</test><test value="1">fbw/gear-grv EQ 1</test></switch>
{kin('Gear','fbw/gear-in','gear/gear-pos-norm',[(0,0),(1,16)])}
<fcs_function name="fbw/brk-l"><function><max><property>/controls/gear/brake-parking</property><product><property>/controls/gear/brake-left</property><property>fbw/auth-brk</property></product></max></function><output>fcs/left-brake-cmd-norm</output></fcs_function>
<fcs_function name="fbw/brk-r"><function><max><property>/controls/gear/brake-parking</property><product><property>/controls/gear/brake-right</property><property>fbw/auth-brk</property></product></max></function><output>fcs/right-brake-cmd-norm</output></fcs_function>
</channel></flight_control>'''
x=f'''<?xml version="1.0"?>
<!-- GENERATED by tools/gen_fdm.py. Derived from FlyByWire A380X (GPLv3) -->
<fdm_config name="A380X" version="2.0" release="ALPHA">
<fileheader><author>FlyByWire Simulations (data), FlightGear conversion</author><description>Airbus A380-842</description></fileheader>
<metrics><wingarea unit="FT2">9096</wingarea><wingspan unit="FT">261.65</wingspan><chord unit="FT">40.3</chord><htailarea unit="FT2">1603</htailarea><htailarm unit="FT">116</htailarm><vtailarea unit="FT2">1300</vtailarea><vtailarm unit="FT">101</vtailarm>{loc('AERORP',12.5,0,2)}{loc('EYEPOINT',91,-1.72,6)}{loc('VRP',0,0,0)}</metrics>
<mass_balance><ixx unit="SLUG*FT2">53559900</ixx><iyy unit="SLUG*FT2">60518042</iyy><izz unit="SLUG*FT2">88229309</izz><emptywt unit="LBS">661403</emptywt>{loc('CG',16,0,2.8)}{pm}</mass_balance>
<ground_reactions>{g}</ground_reactions>
<external_reactions><property value="0">fbw/tug</property><force name="tug" frame="BODY"><function><property>fbw/tug</property></function>{L(99,0,-13)}<direction><x>1</x><y>0</y><z>0</z></direction></force></external_reactions>
<propulsion>{pr}</propulsion>
{fcs}
{aero}
</fdm_config>'''
open(O+'A380X.xml','w').write(x)
M=['0.0','0.2','0.4','0.6','0.8','1.0']
def tab(rows):return '<table><independentVar lookup="row">velocities/mach</independentVar><independentVar lookup="column">atmosphere/density-altitude</independentVar><tableData>\n -10000 0 10000 20000 30000 40000 50000\n'+'\n'.join(m+' '+r for m,r in zip(M,rows))+'\n</tableData></table>'
open(O+'Engines/Trent972.xml','w').write(f'''<?xml version="1.0"?>
<!-- static thrust, N1/N2 from FBW engines.cfg; altitude/Mach lapse estimated -->
<turbine_engine name="Trent972"><milthrust unit="LBS">80213</milthrust><bypassratio>8.5</bypassratio><tsfc>0.50</tsfc><bleed>0.03</bleed><idlen1>17</idlen1><idlen2>60</idlen2><maxn1>97.2</maxn1><maxn2>97.8</maxn2><augmented>0</augmented><injected>0</injected>
<function name="IdleThrust">{tab(['0.045 0.045 0.05 0.055 0.06 0.06 0','0.02 0.02 0.03 0.035 0.045 0.05 0','0 0 0.005 0.015 0.025 0.03 0','-0.03 -0.03 -0.015 0 0.01 0.015 0','-0.05 -0.05 -0.03 -0.01 0 0.01 0','-0.07 -0.07 -0.05 -0.03 -0.01 0 0'])}</function>
<function name="MilThrust">{tab(['1.1 1.0 0.76 0.55 0.38 0.24 0','0.92 0.84 0.65 0.48 0.34 0.215 0','0.79 0.73 0.58 0.44 0.315 0.2 0','0.71 0.66 0.54 0.415 0.3 0.193 0','0.66 0.62 0.51 0.4 0.29 0.187 0','0.6 0.56 0.46 0.36 0.26 0.17 0'])}</function></turbine_engine>''')
open(O+'Engines/direct.xml','w').write('<?xml version="1.0"?>\n<direct name="Direct"></direct>\n')
# gear model: wheel bottom follows the simulated contact point
G=json.load(open('gearcal.json'));zc={str(i):v[3] for i,v in enumerate(gear)};out=[]
for i in map(str,range(5)):
    p,z=G[i]['p'],G[i]['z'];ext=1. if i=='0' else .5
    if i=='0':rows=[(0,1),(1,1)]
    else:
        q=[(b-zc[i],a) for a,b in zip(p,z) if a>=.499];rows=sorted({round(u,3):v for u,v in q}.items())
    out.append((i,ext,rows))
json.dump(out,open('gearmap.json','w'));print(out)
