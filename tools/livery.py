"""MSFS liveries (exterior albedo KTX2/DDS, extracted) -> Models/Liveries. usage: python -I livery.py <dir with one folder per livery> <A380X/Models>
Also adds the texture switches to fuselage.xml and wings.xml (run again after conv.py)."""
import sys,os,re,io,struct,glob,collections
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
SRC,M=sys.argv[1:3];NAME={'D-AIMK':'Lufthansa D-AIMK (neue Farben)','D-AIMC':'Lufthansa D-AIMC (neue Farben)','100Y':'Lufthansa 100 Jahre (D-AIMH)'}
KEYS=['fuse1','fuse2','fuse3','fuse4','fuse5','ext_eng_lh','ext_eng_rh','ext_pylon','ext_wing1','ext_wing2','ext_wingfence']
def key(f):
    b=os.path.basename(f).lower().replace('exterior','ext');b=re.sub(r'^a380x?_','',b);b=re.sub(r'_alb(d|edo)\.png.*$','',b);return b if b in KEYS else None
def bc7(raw,w,h):
    hd=struct.pack('<4s7I44x',b'DDS ',124,0xA1007,h,w,len(raw),0,1)+struct.pack('<2I4s5I',32,4,b'DX10',0,0,0,0,0)+struct.pack('<5I',0x1000,0,0,0,0)+struct.pack('<5I',98,3,0,1,0)
    return Image.open(io.BytesIO(hd+raw)).convert('RGBA')
def dds(im):
    L=[];w,h=im.size
    while True:
        o=io.BytesIO();im.save(o,'DDS',pixel_format='DXT5');L.append(o.getvalue()[128:])
        if max(im.size)==1:break
        im=im.resize((max(1,im.width//2),max(1,im.height//2)),Image.BOX)
    return struct.pack('<4s7I44x',b'DDS ',124,0xA1007,h,w,w*h,0,len(L))+struct.pack('<2I4s5I',32,4,b'DXT5',0,0,0,0,0)+struct.pack('<5I',0x401008,0,0,0,0)+b''.join(L)
def one(a):
    f,out=a
    if os.path.exists(out):return
    d=open(f,'rb').read()
    if d[:4]==b'DDS ':b=d if struct.unpack_from('<I',d,28)[0]>1 else dds(Image.open(io.BytesIO(d)).convert('RGBA'))
    else:
        vk,_,w,h=struct.unpack_from('<4I',d,12);o,l,_=struct.unpack_from('<3Q',d,80);assert vk in(145,146),(f,vk);b=dds(bc7(d[o:o+l],w,h))
    open(out,'wb').write(b)
J=[]
def xml(n,t,name):
    s=f'<?xml version="1.0"?>\n<PropertyList><sim><model><livery>\n <name>{name}</name>\n'+''.join(f' <{k}>{t.get(k,f"Textures/a380x_{k}_albd.dds")}</{k}>\n' for k in KEYS)+'</livery></model></sim></PropertyList>\n'
    open(f'{M}/Liveries/{n}.xml','w',encoding='utf-8').write(s)
os.makedirs(M+'/Liveries',exist_ok=True);xml('FlyByWire',{},'FlyByWire')
for d in sorted(glob.glob(SRC+'/*/')):
    n=os.path.basename(d.rstrip('/\\'));os.makedirs(f'{M}/Liveries/{n}',exist_ok=True);t={}
    for f in glob.glob(d+'*.KTX2')+glob.glob(d+'*.DDS'):
        k=key(f)
        if k:t[k]=f'Liveries/{n}/{k}.dds';J.append((f,f'{M}/{t[k]}'))
    xml(n,t,NAME.get(n,n));print(n,sorted(t))
with ThreadPoolExecutor(3) as p:list(p.map(one,J))
for m in('fuselage','wings'):
    c=collections.defaultdict(list)
    for o in open(f'{M}/{m}.ac').read().split('OBJECT poly')[1:]:
        t=re.search(r'texture "Textures/a380x_(\w+)_albd',o)
        if t and t[1] in KEYS:c[t[1]].append(re.search(r'name "([^"]*)"',o)[1])
    s=open(f'{M}/{m}.xml',encoding='utf-8').read();s=re.sub(r' <!-- livery -->.*?<!-- /livery -->\n','',s,flags=re.S)
    a=''.join(' <animation><type>material</type>'+''.join(f'<object-name>{n}</object-name>' for n in v)+f'<property-base>/sim/model/livery</property-base><texture-prop>{k}</texture-prop><texture>Textures/a380x_{k}_albd.dds</texture></animation>\n' for k,v in c.items())
    i=s.rindex('</PropertyList>');open(f'{M}/{m}.xml','w',encoding='utf-8',newline='\n').write(s[:i]+' <!-- livery -->\n'+a+' <!-- /livery -->\n'+s[i:])
