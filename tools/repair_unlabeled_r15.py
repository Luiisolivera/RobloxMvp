"""Inspecciona componentes conectados de una malla de galería."""
from collections import defaultdict
import struct,sys
from build_gallery_r15 import ROOT,read
import xml.etree.ElementTree as ET

def components(name):
    path=ROOT/f"art/Bosses/{name}/{name}MeshData.rbxmx"
    root=ET.parse(path)
    count=next(int(i.find("./Properties/int64[@name='Value']").text) for i in root.findall(".//Item") if i.find("./Properties/string[@name='Name']").text=="MeshCount")
    decode=read(path)
    points=[]; faces=[]; parent=[]; lookup={}
    def find(i):
        while parent[i]!=i:
            parent[i]=parent[parent[i]]; i=parent[i]
        return i
    for k in range(count):
        raw=decode("Mesh"+str(k)); nv,ni=struct.unpack_from("<II",raw)
        pts=[struct.unpack_from("<5f",raw,8+20*j) for j in range(nv)]
        idx=struct.unpack_from(f"<{ni}I",raw,8+nv*20)
        ids=[]
        for p in pts:
            key=tuple(round(v,5) for v in p[:3])
            if key not in lookup:
                lookup[key]=len(parent); parent.append(len(parent))
            ids.append(lookup[key])
        for i in range(0,ni,3):
            tri=[pts[j] for j in idx[i:i+3]]
            a,b,c=[find(ids[j]) for j in idx[i:i+3]]
            parent[b]=a; parent[c]=a
            faces.append((ids[idx[i]],tri))
    groups=defaultdict(list)
    for i,tri in faces: groups[find(i)].append(tri)
    return list(groups.values()),decode

if __name__=="__main__":
    groups,_=components(sys.argv[1])
    print("components",len(groups))
    for tris in sorted(groups,key=len,reverse=True)[:45]:
        p=[v for t in tris for v in t]
        print(len(tris),[round(min(v[i] for v in p),2) for i in range(3)],[round(max(v[i] for v in p),2) for i in range(3)])
