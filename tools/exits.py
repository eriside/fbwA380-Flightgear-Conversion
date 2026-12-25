"""Runway exits for Brake To Vacate -> A380X/Data/exits/<ICAO>.txt
Sources (GPL, FlightGear project): runways, painted taxi lines and signs of apt.dat, TerraSync ground networks where no line leaves the runway.
usage: python -I exits.py <TerraSync/Airports> <out dir> <apt.dat[.gz]> [more apt.dat, later ones replace airports]
line per runway direction: RWY|length m|threshold lat|lon|heading|elevation ft|displaced m|width m|name:distance m:side:angle;...   (distance from the landing threshold)"""
import gzip,sys,os,glob,math,re
from concurrent.futures import ProcessPoolExecutor
ts,out=sys.argv[1:3];apts=sys.argv[3:]
R=6371000.
LC={1,7,51,57,101,105,108}
def runways():
    """airport -> [runways, taxi lines [[(lat,lon)..]], signs [(lat,lon,name,runways)]]"""
    o={}
    for apt in apts:
        new={};cur=None;ln=None
        def end(close):
            nonlocal ln
            if ln and cur:
                q=ln+[ln[0]] if close else ln;run=[]
                for a,b in zip(q,q[1:]):
                    if a[4]&LC:
                        c1=a[2:4] if a[2] is not None else a[:2];c2=(2*b[0]-b[2],2*b[1]-b[3]) if b[2] is not None else b[:2]
                        n=8 if a[2] is not None or b[2] is not None else 1
                        if not run:run=[a[:2]]
                        for i in range(1,n+1):
                            t=i/n;u=1-t;run.append(tuple(u**3*a[k]+3*u*u*t*c1[k]+3*u*t*t*c2[k]+t**3*b[k] for k in(0,1)))
                    elif run:new[cur][1].append(run);run=[]
                if run:new[cur][1].append(run)
            ln=None
        for l in (gzip.open if apt.endswith('gz') else open)(apt,'rt',encoding='latin1'):
            p=l.split()
            if not p:continue
            k=p[0]
            if k in('1','16','17') and len(p)>4:cur=p[4];elev=p[1];new[cur]=[[],[],[]];ln=None
            elif cur is None:continue
            elif k=='100':
                try:new[cur][0].append((float(p[1]),p[8],float(p[9]),float(p[10]),float(p[11]),p[17],float(p[18]),float(p[19]),float(p[20]),elev))
                except(ValueError,IndexError):pass
            elif k=='120':ln=[]
            elif k in('110','130'):ln=None
            elif ln is not None and k in('111','112','113','114','115','116'):
                try:
                    v=[float(x) for x in p[1:3]];n=3
                    if k in('112','114','116'):v+=[float(p[3]),float(p[4])];n=5
                    else:v+=[None,None]
                    ln.append((*v,{int(x) for x in p[n:] if x.isdigit()}))
                    if k in('113','114','115','116'):end(k in('113','114'))
                except(ValueError,IndexError):ln=None
            elif k=='20' and len(p)>6:
                m=re.match(r'\{@L\}([A-Z]{1,2}\d{0,2}[A-Z]?)(?=\{|$)',p[6])
                if m:new[cur][2].append((float(p[1]),float(p[2]),m[1],re.findall(r'\{@R\}([^{}]*)',p[6])))
        o.update({k:v for k,v in new.items() if v[0]})
    return o
def ll(s):
    m=re.match(r'([NSEW])\s*(\d+)\s+([\d.]+)',s)
    return (int(m[2])+float(m[3])/60)*(-1 if m[1] in'SW' else 1) if m else float(s)
def one(a):
    f,icao,(rws,lines,signs)=a
    try:t=open(f,encoding='utf8',errors='replace').read()
    except OSError:t=''
    at=lambda s:dict(re.findall(r'(\w+)\s*=\s*"([^"]*)"',s));N={};adj={}
    for m in re.finditer(r'<node\b([^>]*)>',t):
        d=at(m[1])
        try:N[d['index']]=(ll(d['lat']),ll(d['lon']))
        except(KeyError,ValueError,TypeError):pass
    for m in re.finditer(r'<arc\b([^>]*)>',t):
        d=at(m[1])
        if d.get('begin') in N and d.get('end') in N and d.get('isPushBackRoute','0')!='1':
            adj.setdefault(d['begin'],{})[d['end']]=d.get('name','').strip();adj.setdefault(d['end'],{}).setdefault(d['begin'],d.get('name','').strip())
    L=[]
    for w,n1,la1,lo1,dp1,n2,la2,lo2,dp2,el in rws:
        k=math.cos(math.radians(la1));xy=lambda p:(math.radians(p[1]-lo1)*k*R,math.radians(p[0]-la1)*R)
        ex,ey=xy((la2,lo2));ln=math.hypot(ex,ey)
        if ln<1500:continue
        ux,uy=ex/ln,ey/ln;P={}
        for i,p in N.items():
            x,y=xy(p);s=x*ux+y*uy;c=x*uy-y*ux   # along, right of centreline
            if -200<s<ln+200 and abs(c)<400:P[i]=(s,c)
        on={i for i,(s,c) in P.items() if abs(c)<=max(w*.4,12) and -30<=s<=ln+30};E=[]
        for i in on:
            for j,nm in adj.get(i,{}).items():
                if j not in P or j in on:continue
                # follow the exit until it is clear of the runway; the name of the first named segment counts
                a,b,name,seen=i,j,nm,{i}
                for _ in range(8):
                    if abs(P[b][1])>w/2+25 and name:break
                    seen.add(b);nx=[(abs(P[q][1]),q,n) for q,n in adj.get(b,{}).items() if q in P and q not in seen and abs(P[q][1])>=abs(P[b][1])-3]
                    if not nx:break
                    d0=math.atan2(P[b][1]-P[a][1],P[b][0]-P[a][0]);nx.sort(key=lambda e:(not e[2],abs(math.remainder(math.atan2(P[e[1]][1]-P[b][1],P[e[1]][0]-P[b][0])-d0,math.tau))))
                    if name and abs(P[b][1])>w/2:break
                    a,b=b,nx[0][1];name=name or nx[0][2]
                s0,c0=P[i];s1,c1=P[b]
                if abs(c1)<w/2+5:continue
                ang=math.degrees(math.atan2(abs(c1-c0),s1-s0));E.append((s0-c0*(s1-s0)/(c1-c0) if abs(c1-c0)>1 else s0,name,1 if c1>0 else -1,ang))
        G=E;E=[]
        for q in lines:      # painted centre lines that leave the runway centre line
            z=[(x*ux+y*uy,x*uy-y*ux) for x,y in map(xy,q)]
            if min(abs(c) for s,c in z)>12 or max(abs(c) for s,c in z)<w/2+15:continue
            for z_ in(z,z[::-1]):
                for i in range(len(z_)-1):
                    if abs(z_[i][1])<=9 and abs(z_[i+1][1])>abs(z_[i][1]) and -30<z_[i][0]<ln+30:
                        j=i+1
                        while j<len(z_)-1 and abs(z_[j][1])<w/2+20 and abs(z_[j+1][1])>=abs(z_[j][1]):j+=1
                        # the last point still on the centre line starts the exit
                        if abs(z_[j][1])<w/2+5 or any(abs(c)<=9 for s,c in z_[i+1:j]):continue
                        (s0,c0),(s1,c1)=z_[i],z_[j];sm,cm=z_[j-1] if abs(c1-z_[j-1][1])>3 else z_[i]
                        E.append((s0,'',1 if c1>0 else -1,math.degrees(math.atan2(abs(c1-cm),s1-sm)),s1,c1))
        E+=[e+(None,None) for e in G if not any(h[2]==e[2] and abs(h[0]-e[0])<150 for h in E)]
        D={n1,n2};SG=[]
        for la,lo,nm,rr in signs:
            x,y=xy((la,lo));s_,c_=x*ux+y*uy,x*uy-y*ux
            if w/2<abs(c_)<230 and -100<s_<ln+100:SG.append((s_,c_,nm,any(d in re.split(r'[-_/]',r_) for r_ in rr for d in D)))
        def nam(e):
            s0,n,sd,an,s1,c1=e;b=None
            t_=math.tan(math.radians(min(max(an,12),168)));best=1e9
            for s_,c_,nm,on_ in SG:
                if c_*sd<=0:continue
                base,cb=(s1,abs(c1)) if s1 is not None else(s0,0);x_=base+(abs(c_)-cb)/t_;d=abs(s_-x_)*min(1,abs(math.sin(math.radians(an)))+.25)+(0 if on_ else 35)
                if d<best:best,b=d,nm
            return b if best<75 else(n if n!='Route' else '')
        E=[(e[0],nam(e),e[2],e[3]) for e in E if -30<e[0]<ln+30]
        for nm,la,lo,dp,rev in((n1,la1,lo1,dp1,0),(n2,la2,lo2,dp2,1)):
            hd=math.degrees(math.atan2(ux,uy))%360
            if rev:hd=(hd+180)%360
            o={}
            for s,n,sd,an in E:
                d=(ln-s if rev else s)-dp;an_=180-an if rev else an;sd_=-sd if rev else sd
                if d<300 or an_>125:continue
                q=re.sub(r'[|:;\s]','',n)[:5];key=(q,sd_,round(d/60))
                if key not in o or o[key][3]>an_:o[key]=(q,d,sd_,an_)
            z=sorted(o.values(),key=lambda e:e[1]);res=[]
            for e in z:
                if any(r_[2]==e[2] and (r_[0]==e[0]!='' and e[1]-r_[1]<450 or e[1]-r_[1]<70) for r_ in res):continue
                res.append(e)
            c_=0;tx=[]
            for q,d,sd,an in res:
                c_+=1;tx.append(f"{q or 'X%d'%c_}:{d:.0f}:{'R' if sd>0 else 'L'}:{an:.0f}")
            la_=la+math.degrees(dp*math.cos(math.radians(hd))/R);lo_=lo+math.degrees(dp*math.sin(math.radians(hd))/R)/k
            L.append(f'{nm}|{ln-dp:.0f}|{la_:.6f}|{lo_:.6f}|{hd:.2f}|{el}|{dp:.0f}|{w:.0f}|{";".join(tx)}')
    if L:open(os.path.join(out,icao+'.txt'),'w',newline='\n').write('\n'.join(L)+'\n')
    return len(L)
if __name__=='__main__':
    os.makedirs(out,exist_ok=True);rw=runways();print(len(rw),'airports')
    g={os.path.basename(f).split('.')[0]:f for f in glob.glob(os.path.join(ts,'*','*','*','*.groundnet.xml'))}
    J=[(g.get(i,''),i,r) for i,r in rw.items() if (i in g or r[1]) and max(math.hypot(math.radians(e[6]-e[2]),math.radians(e[7]-e[3])*math.cos(math.radians(e[2])))*R for e in r[0])>1500]
    with ProcessPoolExecutor(6) as ex:n=list(ex.map(one,J,chunksize=20))
    print(len(J),'airports with lines or ground network,',sum(1 for x in n if x),'written')
