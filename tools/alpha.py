"""FlightGear blends every texture that has alpha; MSFS ignores it for OPAQUE materials and cuts at 0.5 for MASK.  usage: alpha.py texturedir"""
import sys,numpy as np
from PIL import Image
a=sys.argv;tex=a.pop(1);a[1:]=['-','-'];sys.path.insert(0,'.')
from tex import dds,enc
for f,mode in(('a380x_cockpit_sidewall02_albd','OPAQUE'),('a380x_cockpit_mip03_albd','MASK')):
    p=f'{tex}/{f}.dds';im=Image.open(p).convert('RGBA');W,H=im.size;m=[]
    while True:
        x=np.asarray(im).copy();x[...,3]=255 if mode=='OPAQUE' else np.where(x[...,3]>=128,255,0);m.append(enc(Image.fromarray(x)))
        if max(im.size)==1:break
        im=im.resize((max(1,im.width//2),max(1,im.height//2)),Image.BOX)
    open(p,'wb').write(dds(W,H,b'DXT5',m));print(f,mode,W,H)
