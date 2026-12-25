"""print heading behaviour of the roll_* cases of jsbtest.py. usage: rollshow.py workdir"""
import csv,sys,glob
for f in sorted(glob.glob(sys.argv[1]+'/jt_roll*/o.csv')):
    R=list(csv.reader(open(f)));H=[h.strip() for h in R[0]]
    def c(*k):
        r=[i for i,h in enumerate(H) if any(q in h for q in k)];return r[0] if r else None
    I=[0,c('vc-kts'),c('psi-deg'),c('phi-deg'),c('unit[0]/side','Nose'),c('unit[1]/side'),c('unit[3]/side'),c('rudder-pos-rad'),c('v-fps')]
    if f==sorted(glob.glob(sys.argv[1]+'/jt_roll*/o.csv'))[0]:print([H[i] if i is not None else None for i in I])
    print(f.replace('\\','/').split('/')[-2],' | '.join(' '.join('%.7g'%round(float(x[i]),2) if i is not None else '-' for i in I) for x in R[1::12]))
