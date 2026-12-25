import sys,json,numpy as np,collections;from gl import G
r=sys.argv[1]+'/attachments/flybywire/Part_Interior_Cockpit/model/A380_COCKPIT_LOD0'
sz={x['path'].split('/')[-1]:x.get('size',0) for x in json.load(open(sys.argv[1]+'/../tree.json'))['tree'] if 'Part_Interior_Cockpit/texture' in x['path']}
for l in sys.argv[2]:
    g=G(r+l+'.gltf');T=collections.Counter();O=collections.Counter();box={}
    A=g.g['accessors']
    for i,n in enumerate(g.N):
        if 'mesh' in n:
            for p in g.g['meshes'][n['mesh']]['primitives']:
                c=p.get('extras',{}).get('ASOBO_primitive',{}).get('PrimitiveCount',A[p['indices']]['count']//3);T[p.get('material')]+=c;O[p.get('material')]+=1
    print('== LOD',l,'nodes',len(g.N),'mesh nodes',sum(O.values()),'tris',sum(T.values()),'anims',len(g.an),'skins',len(g.g.get('skins',[])),'gltf ext',g.g.get('extensionsUsed'))
    for m,c in T.most_common(70):
        mt=g.g['materials'][m] if m is not None else {};b=mt.get('pbrMetallicRoughness',{}).get('baseColorTexture');im=''
        if b:
            t=g.g['textures'][b['index']];im=g.g['images'][t.get('source',t.get('extensions',{}).get('MSFT_texture_dds',{}).get('source'))]['uri'].split('\\')[-1]
        e='E' if 'emissiveTexture' in mt else '';print(f"  {c:8} {O[m]:4} {mt.get('name')} {mt.get('alphaMode','')} {im} {sz.get(im.upper(),sz.get(im,0))/1e6:.0f}MB {e} {[x for x in mt.get('extensions',{})]}")
    if l=='0':
        print('SCREENS')
        for i,n in enumerate(g.N):
            if 'mesh' in n:
                for p in g.g['meshes'][n['mesh']]['primitives']:
                    mt=g.g['materials'][p['material']] if 'material' in p else {}
                    if any(k in (n['name']+mt.get('name','')).upper() for k in('SCREEN','DISPLAY','PFD','MFD','EWD','_SD','ISIS','OIT','ND_','DU_')):
                        for q in [x for x in g.prims(i) if x[0]==p.get('material')][:1]:
                            P=q[1];print('  ',n['name'],'|',mt.get('name'),'FG x',(-P[:,2]).min().round(3),(-P[:,2]).max().round(3),'y',(-P[:,0]).min().round(3),(-P[:,0]).max().round(3),'z',P[:,1].min().round(3),P[:,1].max().round(3),'v',len(P))
