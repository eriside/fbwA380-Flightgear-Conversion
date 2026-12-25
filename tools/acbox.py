import sys,re,numpy as np
for f in sys.argv[1:]:
    n=None;L=open(f'../A380X/Models/{f}.ac').read().split('\n');i=0
    while i<len(L):
        if L[i].startswith('name'):n=L[i][6:-1]
        if L[i].startswith('numvert'):
            k=int(L[i].split()[1]);P=np.array([l.split() for l in L[i+1:i+1+k]],float);P=P[:,[0,2,1]]*[1,-1,1];print(f'{n:18}{k:7} x',P[:,0].min().round(1),P[:,0].max().round(1),' y',P[:,1].min().round(1),P[:,1].max().round(1),' z',P[:,2].min().round(1),P[:,2].max().round(1));i+=k
        i+=1
