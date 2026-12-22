"""Comprueba las piezas y la conservación de superficie de los recursos R15."""
import json
import math
import struct
from pathlib import Path
import xml.etree.ElementTree as ET
from build_gallery_r15 import ROOT,NAMES,read

def meshes(path):
    root=ET.parse(path)
    count=next(int(i.find("./Properties/int64[@name='Value']").text) for i in root.findall(".//Item")
               if i.find("./Properties/string[@name='Name']").text=="MeshCount")
    decode=read(path)
    for k in range(count):
        raw=decode("Mesh"+str(k))
        nv,ni=struct.unpack_from("<II",raw)
        points=[struct.unpack_from("<5f",raw,8+20*i) for i in range(nv)]
        indices=struct.unpack_from(f"<{ni}I",raw,8+nv*20)
        assert nv<60000 and ni%3==0 and max(indices)<nv
        yield points,indices

def area(path):
    total=0
    for points,indices in meshes(path):
        for i in range(0,len(indices),3):
            a,b,c=(points[j] for j in indices[i:i+3])
            u=[b[j]-a[j] for j in range(3)]
            v=[c[j]-a[j] for j in range(3)]
            total+=math.sqrt((u[1]*v[2]-u[2]*v[1])**2+(u[2]*v[0]-u[0]*v[2])**2+(u[0]*v[1]-u[1]*v[0])**2)/2
    return total

for name in NAMES:
    folder=ROOT/"art/Bosses"/name
    path=folder/"R15"/(name+"R15MeshData.rbxmx")
    root=ET.parse(path)
    vals={i.find("./Properties/string[@name='Name']").text:i.find("./Properties/string[@name='Value']").text
          for i in root.findall(".//Item") if i.get("class")=="StringValue"}
    layout=json.loads(vals["R15"])
    mapping=json.loads(vals["Parts"])
    assert len(layout)==15 and len(set(mapping))==15
    known={"HumanoidRootPart"}
    for part,parent,*_ in layout:
        assert parent in known and part in mapping
        known.add(part)
    ratio=area(path)/area(folder/(name+"MeshData.rbxmx"))
    if name=="Hidan":
        assert 0.999<ratio<1.08,(name,ratio)
    else:
        assert abs(ratio-1)<.001,(name,ratio)
    print(name, "15 piezas",f"superficie {ratio:.5f}")
