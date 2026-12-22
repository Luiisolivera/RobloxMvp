"""Genera piezas R15 de los datos de galería sin modificar las mallas originales."""
import base64
from compression import zstd
import json
from pathlib import Path
import struct
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
NAMES = ["DemonioBlanco","Sukuna","Pain","Madara","Fana","Vanica","Licht","Zenon",
         "Zabuza","Kimimaro","Kakuzu","Hidan","Deidara"]

def read(path):
    root = ET.parse(path).getroot()
    folder = root.find("Item")
    values = {}
    for item in folder.findall("Item"):
        props = item.find("Properties")
        name = props.find("./string[@name='Name']").text
        value = props.find("./string[@name='Value']")
        if value is not None:
            values[name] = value.text or ""
    def decode(key):
        chunks = "".join(values[f"{key}_{i}"] for i in range(sum(k.startswith(key+"_") for k in values)))
        return zstd.decompress(base64.b64decode(chunks))
    return decode

def split(poly, axis, value):
    """Recorta una cara y conserva las coordenadas UV interpoladas."""
    low, high = [], []
    for a,b in zip(poly,poly[1:]+poly[:1]):
        da,db = a[axis]-value,b[axis]-value
        if da <= 0: low.append(a)
        if da >= 0: high.append(a)
        if da*db < 0:
            t = da/(da-db)
            p = tuple(x+(y-x)*t for x,y in zip(a,b))
            low.append(p)
            high.append(p)
    return low,high

def generate(name):
    source = ROOT / f"art/Bosses/{name}/{name}MeshData.rbxmx"
    decode = read(source)
    root = ET.parse(source).getroot()
    count = next(int(i.find("./Properties/int64[@name='Value']").text) for i in root.findall(".//Item") if i.find("./Properties/string[@name='Name']").text == "MeshCount")
    meshes = []
    for i in range(count):
        raw = decode(f"Mesh{i}")
        nv,ni = struct.unpack_from("<II",raw)
        points = [struct.unpack_from("<5f",raw,8+20*j) for j in range(nv)]
        indices = struct.unpack_from(f"<{ni}I",raw,8+nv*20)
        meshes.append((points,indices))
    allpoints = [p for points,_ in meshes for p in points]
    floor,top = min(p[1] for p in allpoints),max(p[1] for p in allpoints)
    h = top-floor
    y = lambda f: floor+h*f
    # Árbol de planos en proporciones de la altura de la figura.
    t_pose = name in {"DemonioBlanco","Sukuna","Pain","Fana","Licht"}
    reach = min(max(abs(p[0]) for p in allpoints), h*.40)
    shoulder = min(h*.19, reach*.52) if t_pose else h*.145
    elbow, wrist = (reach*.72, reach*.89) if t_pose else (h*.20, h*.20)
    def tree():
        torso = (1,y(.47),"LowerTorso","UpperTorso")
        legs = (0,0,
            (1,y(.055),"RightFoot",(1,y(.20),"RightLowerLeg","RightUpperLeg")),
            (1,y(.055),"LeftFoot",(1,y(.20),"LeftLowerLeg","LeftUpperLeg")))
        core = (1,y(.39),legs,torso)
        if t_pose:
            def arm(side, sign):
                hand,lower,upper = side+"Hand",side+"LowerArm",side+"UpperArm"
                if sign > 0:
                    return (0,wrist,(0,elbow,upper,lower),hand)
                return (0,-wrist,hand,(0,-elbow,lower,upper))
            lateral = (0,-shoulder,arm("Right",-1),(0,shoulder,core,arm("Left",1)))
            return (1,y(.75),(1,y(.46),core,lateral),"Head")
        def hanging(side):
            return (1,y(.46),side+"Hand",(1,y(.56),side+"LowerArm",side+"UpperArm"))
        lateral = (0,-shoulder,hanging("Right"),(0,shoulder,core,hanging("Left")))
        return (1,y(.75),(1,y(.39),core,lateral),"Head")
    # Los brazos quedan separados por los planos laterales a lo largo del cuerpo.
    parts = {}
    def route(poly,node):
        if len(poly)<3: return
        if isinstance(node,str):
            target = parts.setdefault(node,[])
            for i in range(1,len(poly)-1):
                tri = (poly[0],poly[i],poly[i+1])
                a,b,c = tri
                u = [b[j]-a[j] for j in range(3)]
                v = [c[j]-a[j] for j in range(3)]
                cross = (u[1]*v[2]-u[2]*v[1],u[2]*v[0]-u[0]*v[2],u[0]*v[1]-u[1]*v[0])
                if sum(k*k for k in cross)>1e-14: target.append(tri)
            return
        axis,value,left,right = node
        lo,hi = split(poly,axis,value)
        # Las caras coplanares se asignan una sola vez.
        if lo == hi: route(lo,left)
        else:
            route(lo,left)
            route(hi,right)
    for points,indices in meshes:
        for i in range(0,len(indices),3):
            route([points[j] for j in indices[i:i+3]],tree())
    order = ["LowerTorso","UpperTorso","Head"] + [
        s+p for s in ("Left","Right") for p in ("UpperArm","LowerArm","Hand","UpperLeg","LowerLeg","Foot")]
    missing = [p for p in order if not parts.get(p)]
    if missing: raise ValueError(f"{name}: faltan piezas {missing}")
    layout = [["LowerTorso","HumanoidRootPart","Root",0,y(.39),0],
              ["UpperTorso","LowerTorso","Waist",0,y(.47),0],
              ["Head","UpperTorso","Neck",0,y(.75),0]]
    for s,sign in (("Left",1),("Right",-1)):
        for part,parent,joint,x,z in [
            ("UpperArm","UpperTorso","Shoulder",shoulder/h,.62),
            ("LowerArm",s+"UpperArm","Elbow",elbow/h if t_pose else .20,.61 if t_pose else .56),
            ("Hand",s+"LowerArm","Wrist",wrist/h if t_pose else .20,.60 if t_pose else .46),
            ("UpperLeg","LowerTorso","Hip",.085,.39),
            ("LowerLeg",s+"UpperLeg","Knee",.09,.20),
            ("Foot",s+"LowerLeg","Ankle",.09,.055)]:
            layout.append([s+part,parent,s+joint,sign*h*x,y(z),0])
    doc = ET.Element("roblox",version="4")
    def item(parent,cls,key,value=None):
        obj=ET.SubElement(parent,"Item",{"class":cls})
        props=ET.SubElement(obj,"Properties")
        ET.SubElement(props,"string",name="Name").text=key
        if value is not None:
            ET.SubElement(props,"int64" if cls=="IntValue" else "string",name="Value").text=str(value)
        return obj
    folder=item(doc,"Folder",name+"R15")
    def encode(key,raw):
        data=base64.b64encode(zstd.compress(raw,level=14)).decode()
        chunks=[data[i:i+88000] for i in range(0,len(data),88000)]
        for i,chunk in enumerate(chunks): item(folder,"StringValue",f"{key}_{i}",chunk)
        item(folder,"IntValue",key+"Count",len(chunks))
    encode("Atlas",decode("Atlas"))
    mapping=[]
    for part in order:
        tris=parts[part]
        for start in range(0,len(tris),5400):
            rows=tris[start:start+5400]
            vertices={}
            indices=[vertices.setdefault(struct.pack("<5f",*p),len(vertices)) for tri in rows for p in tri]
            raw=struct.pack("<II",len(vertices),len(indices))+b"".join(vertices)+struct.pack(f"<{len(indices)}I",*indices)
            encode(f"Mesh{len(mapping)}",raw)
            mapping.append(part)
    item(folder,"IntValue","MeshCount",len(mapping))
    item(folder,"StringValue","R15",json.dumps(layout,separators=(",",":")))
    item(folder,"StringValue","Parts",json.dumps(mapping,separators=(",",":")))
    dest=ROOT/f"art/Bosses/{name}/R15/{name}R15MeshData.rbxmx"
    dest.parent.mkdir(exist_ok=True)
    ET.ElementTree(doc).write(dest,encoding="utf-8")
    print(name,len(mapping),"mallas",sum(map(len,parts.values())),"triángulos",flush=True)

if __name__=="__main__":
    import sys
    for name in sys.argv[1:] or NAMES: generate(name)

