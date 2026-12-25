"""KTX2 (BC1/BC3/BC5s) -> DDS, only mip levels <= MAXS are downloaded. usage: tex.py tree.json outdir"""
import json,sys,struct,io,urllib.request,urllib.parse,os
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image
MAXS=int(sys.argv[4]) if len(sys.argv)>4 else 2048
def dds(w,h,four,levels):
    bs=8 if four==b'DXT1' else 16
    hd=struct.pack('<4s7I44x',b'DDS ',124,0xA1007,h,w,((w+3)//4)*((h+3)//4)*bs,0,len(levels))
    hd+=struct.pack('<2I4s5I',32,4,four,0,0,0,0,0)+struct.pack('<5I',0x401008,0,0,0,0)
    return hd+b''.join(levels)
def bc4s(b):
    b=b.reshape(-1,8); r0=np.maximum(b[:,0].view(np.int8).astype(float),-127);r1=np.maximum(b[:,1].view(np.int8).astype(float),-127)
    pal=np.zeros((len(b),8));pal[:,0]=r0;pal[:,1]=r1;g=r0>r1
    for i in range(1,7): pal[:,i+1]=np.where(g,((7-i)*r0+i*r1)/7,((5-i)*r0+i*r1)/5 if i<5 else (-127 if i==5 else 127))
    bits=sum(b[:,2+i].astype(np.uint64)<<np.uint64(8*i) for i in range(6))
    idx=np.stack([(bits>>np.uint64(3*i))&np.uint64(7) for i in range(16)],1).astype(int)
    return np.take_along_axis(pal,idx,1)/127
def bc5s(d,w,h):
    a=np.frombuffer(d,np.uint8).reshape(-1,16);bw,bh=(w+3)//4,(h+3)//4
    f=lambda x:bc4s(x.copy()).reshape(bh,bw,4,4).swapaxes(1,2).reshape(bh*4,bw*4)[:h,:w]
    x,y=f(a[:,:8]),f(a[:,8:]);z=np.sqrt(np.clip(1-x*x-y*y,0,1))
    return Image.fromarray(np.clip((np.stack([x,y,z],-1)*.5+.5)*255+.5,0,255).astype(np.uint8))
def enc(im):
    o=io.BytesIO();im.convert('RGBA').save(o,'DDS',pixel_format='DXT5');return o.getvalue()[128:]
def conv(x):
    n=x['path'].split('/')[-1];out=os.path.join(sys.argv[2],n.split('.')[0].lower()+'.dds')
    if os.path.exists(out): return
    u='https://raw.githubusercontent.com/flybywiresim/aircraft-large-files/master/'+urllib.parse.quote(x['path'])
    rd=lambda a,b:urllib.request.urlopen(urllib.request.Request(u,headers={'Range':f'bytes={a}-{b}'}),timeout=60).read()
    d=rd(0,1023);vk,_,w,h,_,_,_,lv,_=struct.unpack_from('<9I',d,12)
    L=[struct.unpack_from('<3Q',d,80+24*i) for i in range(lv)];s=0
    while max(w>>s,h>>s)>MAXS and s<lv-1: s+=1
    data=rd(0,L[s][0]+L[s][1]-1); W,H=w>>s,h>>s
    if vk in(145,146):                          # BC7: decode via DX10 header, re-encode as DXT5
        raw=data[L[s][0]:L[s][0]+L[s][1]];hd=struct.pack('<4s7I44x',b'DDS ',124,0xA1007,H,W,len(raw),0,1)+struct.pack('<2I4s5I',32,4,b'DX10',0,0,0,0,0)+struct.pack('<5I',0x1000,0,0,0,0)+struct.pack('<5I',98,3,0,1,0)
        im=Image.open(io.BytesIO(hd+raw)).convert('RGBA');m=[]
        while max(im.size)>MAXS:im=im.resize((im.width//2,im.height//2),Image.BOX)
        W,H=im.size
        while True:
            m.append(enc(im))
            if max(im.size)==1:break
            im=im.resize((max(1,im.width//2),max(1,im.height//2)),Image.BOX)
        b=dds(W,H,b'DXT5',m)
    elif vk in(133,137) and max(W,H)>MAXS:       # too few mip levels in the source: decode, scale, re-encode
        im=Image.open(io.BytesIO(dds(W,H,b'DXT1' if vk==133 else b'DXT5',[data[L[s][0]:L[s][0]+L[s][1]]]))).convert('RGBA');m=[]
        while max(im.size)>MAXS:im=im.resize((im.width//2,im.height//2),Image.BOX)
        while True:
            m.append(enc(im))
            if max(im.size)==1:break
            im=im.resize((max(1,im.width//2),max(1,im.height//2)),Image.BOX)
        b=dds(min(W,MAXS),min(H,MAXS),b'DXT5',m)
    elif vk in(133,137): b=dds(W,H,b'DXT1' if vk==133 else b'DXT5',[data[o:o+l] for o,l,_ in L[s:]])
    elif vk==142:
        im=bc5s(data[L[s][0]:L[s][0]+L[s][1]],W,H);m=[]
        while True:
            m.append(enc(im))
            if max(im.size)==1:break
            im=im.resize((max(1,im.width//2),max(1,im.height//2)),Image.BOX)
        b=dds(W,H,b'DXT5',m)
    else: return n+' unsupported '+str(vk)
    open(out,'wb').write(b)
if __name__=='__main__':
    import re
    t=[x for x in json.load(open(sys.argv[1]))['tree'] if 'fbw-a380x' in x['path'] and (re.search(sys.argv[3],x['path']) if len(sys.argv)>3 else '/common/texture/' in x['path']) and x['path'].endswith(('ALBD.PNG.KTX2','NORM.PNG.KTX2','EMIS.PNG.KTX2'))]
    def g(x):
        for i in range(3):
            try: return conv(x)
            except Exception as e: err=f"{x['path'].split('/')[-1]} {e!r}"
        return 'FAIL '+err
    with ThreadPoolExecutor(6) as p: r=[q for q in p.map(g,t) if q]
    print(len(t),'textures;',r)
