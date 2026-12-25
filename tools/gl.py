"""minimal MSFS-glTF reader: global matrices, animation sampling, skin baking"""
import json,numpy as np,os
CT={5120:np.int8,5121:np.uint8,5122:np.int16,5123:np.uint16,5125:np.uint32,5126:np.float32};NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
def trs(t,r,s):
    x,y,z,w=np.array(r,float)/np.linalg.norm(r);M=np.eye(4)
    M[:3,:3]=np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])*np.array(s)
    M[:3,3]=t;return M
class G:
    def __init__(s,f):
        s.g=json.load(open(f,encoding='utf-8'));s.N=s.g['nodes'];s.b=open(f[:-5]+'.bin','rb').read()
        s.par={c:i for i,n in enumerate(s.N) for c in n.get('children',[])}
        s.an={}
        for a in s.g.get('animations',[]):
            ch=[(c['target']['node'],c['target']['path'],s.acc(a['samplers'][c['sampler']]['input'])[:,0],s.acc(a['samplers'][c['sampler']]['output'])) for c in a['channels']]
            s.an[a['name']]=(ch,min(c[2][0] for c in ch),max(c[2][-1] for c in ch))
        s.rest=s.globs({})
    def acc(s,i):
        a=s.g['accessors'][i];v=s.g['bufferViews'][a['bufferView']];dt=np.dtype(CT[a['componentType']]);n=NC[a['type']]
        st=v.get('byteStride') or dt.itemsize*n;o=v.get('byteOffset',0)+a.get('byteOffset',0)
        r=np.ndarray((a['count'],n),dt,s.b,o,(st,dt.itemsize))
        if a.get('normalized'): r=r/np.iinfo(dt).max
        return r
    def globs(s,pose):
        """pose {anim: 0..1}"""
        ov={}
        for a,p in pose.items():
            ch,t0,t1=s.an[a];t=t0+p*(t1-t0)
            for n,path,ti,v in ch:
                k=min(max(np.searchsorted(ti,t)-1,0),len(ti)-1);k2=min(k+1,len(ti)-1)
                f=0 if ti[k2]==ti[k] else np.clip((t-ti[k])/(ti[k2]-ti[k]),0,1);a0,a1=v[k].astype(float),v[k2].astype(float)
                if path=='rotation' and a0@a1<0:a1=-a1
                ov.setdefault(n,{})[path]=a0*(1-f)+a1*f
        out=[None]*len(s.N)
        def w(i,M):
            n=s.N[i];o=ov.get(i,{})
            L=np.array(n['matrix'],float).reshape(4,4).T if 'matrix' in n else trs(o.get('translation',n.get('translation',[0,0,0])),o.get('rotation',n.get('rotation',[0,0,0,1])),o.get('scale',n.get('scale',[1,1,1])))
            out[i]=M@L
            for c in n.get('children',[]):w(c,out[i])
        for i in s.g['scenes'][0]['nodes']:w(i,np.eye(4))
        return out
    def chain(s,i):
        r=[]
        while i is not None:r.append(i);i=s.par.get(i)
        return r[::-1]
    def onebased(s,q):
        if not hasattr(s,'_ob'):s._ob={}
        if q not in s._ob:
            nj=len(s.g['skins'][q]['joints']);m=0
            for n in s.N:
                if n.get('skin')==q and 'mesh' in n:
                    for p in s.g['meshes'][n['mesh']]['primitives']:
                        A=p['attributes']
                        if 'JOINTS_0' in A:
                            J=s.acc(A['JOINTS_0']);W=s.acc(A['WEIGHTS_0']);m=max(m,int(J[:,:W.shape[1]][W>0].max()))
            s._ob[q]=m>=nj
        return s._ob[q]
    def prims(s,i):
        """world space rest: yields material,P,N,UV,tris,joint per vertex (node idx)"""
        n=s.N[i]
        for p in s.g['meshes'][n['mesh']]['primitives']:
            A=p['attributes'];P=s.acc(A['POSITION']).astype(float);N=s.acc(A['NORMAL'])[:,:3]/127.;x=p.get('extras',{}).get('ASOBO_primitive',{})
            uv=s.acc(A['TEXCOORD_0']);uv=np.frombuffer(uv.tobytes(),np.float16).reshape(-1,2).astype(float)
            ix=s.acc(p['indices'])[:,0].astype(int);st=x.get('StartIndex',0);cnt=x.get('PrimitiveCount',len(ix)//3)*3;ix=ix[st:st+cnt]+x.get('BaseVertexIndex',0)
            T=ix.reshape(-1,3);used=np.unique(T);rm=np.zeros(len(P),int);rm[used]=np.arange(len(used));T=rm[T];P,N,uv=P[used],N[used],uv[used]
            if 'skin' in n and 'JOINTS_0' in A:
                sk=s.g['skins'][n['skin']];J=s.acc(A['JOINTS_0'])[used].astype(int);W=s.acc(A['WEIGHTS_0'])[used].astype(float) if 'WEIGHTS_0' in A else np.ones((len(used),1))
                J=J[:,:W.shape[1]];W=W/np.maximum(W.sum(1,keepdims=True),1e-9)
                IB=s.acc(sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1).astype(float);JM=np.stack([s.rest[j]@IB[k] for k,j in enumerate(sk['joints'])])
                # skins whose indices reach len(joints) are 1-based: 0 = neutral bone stripped by the exporter
                q=n['skin'];par=s.par.get(i);jl=np.array(sk['joints'])
                if s.onebased(q):
                    JM=np.concatenate([JM[:1],JM]);jl=np.concatenate([[par if par is not None else i],jl])
                # vertices are stored in armature space
                if par is not None:
                    if 'ELEVATOR_WINGFLEX' in s.N[par].get('name',''):par=s.par[par]      # armature exported without its parent transform
                    JM=s.rest[par]@JM
                M=(JM[J]*W[...,None,None]).sum(1);jt=jl[J];JW=(jt,W)
            else: M=np.repeat(s.rest[i][None],len(used),0);JW=(np.full((len(used),1),i),np.ones((len(used),1)))
            P=np.einsum('nij,nj->ni',M[:,:3,:3],P)+M[:,:3,3];N=np.einsum('nij,nj->ni',M[:,:3,:3],N)
            yield p.get('material'),P,N,uv,T,JW
