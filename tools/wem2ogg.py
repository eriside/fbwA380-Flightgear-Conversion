"""Wwise Vorbis (.wem) -> Ogg Vorbis, after the format description in ww2ogg (hcs64, BSD).  usage: wem2ogg.py codebooks.bin in.wem out.ogg [...]   GPLv3"""
import struct,sys
class R:
    def __init__(s,b):s.v=int.from_bytes(b,'little');s.p=0;s.n=len(b)*8
    def __call__(s,n):
        assert s.p+n<=s.n,'read past end';r=(s.v>>s.p)&((1<<n)-1);s.p+=n;return r
class W:
    def __init__(s):s.v=0;s.p=0
    def __call__(s,x,n):s.v|=x<<s.p;s.p+=n;return x
    def b(s):return s.v.to_bytes((s.p+7)//8,'little')
def ilog(v):return v.bit_length()
def quant(e,d):
    r=1
    while (r+1)**d<=e:r+=1
    return r
def book(lib,i,o):
    t,=struct.unpack_from('<I',lib,len(lib)-4);a,b=struct.unpack_from('<2I',lib,t+4*i);r=R(lib[a:b]);c=lambda n,m=None:o(r(n),m or n)
    o(0x564342,24);dim=c(4,16);ent=c(14,24)
    if c(1):
        c(5);k=0
        while k<ent:k+=c(ilog(ent-k))
        assert k==ent
    else:
        l=r(3);sp=c(1)
        for _ in range(ent):
            if not sp or c(1):c(l,5)
    if c(1,4):
        c(32);c(32);vl=c(4)+1;c(1)
        for _ in range(quant(ent,dim)):c(vl)
def crcinit():
    T=[]
    for i in range(256):
        r=i<<24
        for _ in range(8):r=((r<<1)^0x04c11db7 if r&0x80000000 else r<<1)&0xffffffff
        T.append(r)
    return T
CT=crcinit()
def pages(pk):   # [(bytes, granule)]
    out=[];seq=0;cur=[];
    def flush(l,fl):
        nonlocal seq
        seg=b''.join(bytes([255]*(len(p)//255)+[len(p)%255]) for p,_ in l);h=b'OggS'+bytes([0,fl])+struct.pack('<qIII',l[-1][1],0x3808,seq,0)+bytes([len(seg)])+seg;d=h+b''.join(p for p,_ in l);c=0
        for x in d:c=((c<<8)&0xffffffff)^CT[(c>>24)^x]
        out.append(d[:22]+struct.pack('<I',c)+d[26:]);seq+=1
    flush(pk[:1],2);flush(pk[1:3],0);l=[];n=0
    for p in pk[3:]:
        k=len(p[0])//255+1
        if n+k>255 or len(l)>=40:flush(l,0);l=[];n=0
        l.append(p);n+=k
    flush(l,4);return b''.join(out)
def conv(lib,w):
    ch={};q=12
    while q<len(w)-8:t=w[q:q+4];l,=struct.unpack_from('<I',w,q+4);ch[t]=w[q+8:q+8+l];q+=8+l+(l&1 if t!=b'data' else 0)
    f=ch[b'fmt '];D=ch[b'data'];cod,nc,hz,bps=struct.unpack_from('<HHII',f);assert cod==0xffff and len(f)==0x42
    total,sig=struct.unpack_from('<2I',f,0x18);so,ao=struct.unpack_from('<2I',f,0x28);b0,b1=f[0x40],f[0x41];assert sig not in(0x4a,0x4b,0x69,0x70)
    n,=struct.unpack_from('<H',D,so);r=R(D[so+2:so+2+n]);o=W();c=lambda n:o(r(n),n)
    for x in b'\x05vorbis':o(x,8)
    nb=c(8)+1
    for _ in range(nb):book(lib,r(10),o)
    o(0,6);o(0,16)
    for _ in range(c(6)+1):
        o(1,16);pc=[c(4) for _ in range(c(5))];dims=[]
        for _ in range(max(pc)+1):
            dims.append(c(3)+1);sc=c(2)
            if sc:c(8)
            for _ in range(1<<sc):c(8)
        c(2);rb=c(4)
        for x in pc:
            for _ in range(dims[x]):c(rb)
    for _ in range(c(6)+1):
        o(r(2),16);c(24);c(24);c(24);cl=c(6)+1;c(8);cas=[]
        for _ in range(cl):lo=c(3);cas.append(lo+(c(5)*8 if c(1) else 0))
        for x in cas:
            for _ in range(bin(x).count('1')):c(8)
    for _ in range(c(6)+1):
        o(0,16);sm=1
        if c(1):sm=c(4)+1
        if c(1):
            for _ in range(c(8)+1):c(ilog(nc-1));c(ilog(nc-1))
        assert c(2)==0
        if sm>1:
            for _ in range(nc):c(4)
        for _ in range(sm):c(8);c(8);c(8)
    nm=c(6)+1;fl=[]
    for _ in range(nm):fl.append(c(1));o(0,16);o(0,16);c(8)
    o(1,1);assert r.p<=r.n and r.n-r.p<8;mb=ilog(nm-1)
    idh=b'\x01vorbis'+struct.pack('<IBIiiiBB',0,nc,hz,0,bps*8,0,b0|b1<<4,1);v=b'FlyByWire A32NX sound, converted by wem2ogg.py';com=b'\x03vorbis'+struct.pack('<I',len(v))+v+struct.pack('<I',0)+b'\x01'
    P=[];q=ao
    while q+2<=len(D):l,=struct.unpack_from('<H',D,q);P.append(D[q+2:q+2+l]);q+=2+l
    pk=[(idh,0),(com,0),(o.b(),0)];prev=0;g=0;last=None
    for i,p in enumerate(P):
        x=int.from_bytes(p,'little');m=x&((1<<mb)-1);a=W();a(0,1);a(m,mb)
        if fl[m]:
            nx=fl[P[i+1][0]&((1<<mb)-1)] if i+1<len(P) and P[i+1] else 0;a(prev,1);a(nx,1)
        prev=fl[m];a(x>>mb,len(p)*8-mb);bs=1<<(b1 if fl[m] else b0)
        if last:g+=(last+bs)//4
        last=bs;pk.append((a.b(),min(g,total)))
    return pages(pk),total/hz,nc,hz
if __name__=='__main__':
    lib=open(sys.argv[1],'rb').read()
    for i in range(2,len(sys.argv)-1,2):d,s,c,h=conv(lib,open(sys.argv[i],'rb').read());open(sys.argv[i+1],'wb').write(d);print(sys.argv[i+1],round(s,1),'s',c,'ch',h,'Hz',len(d))
