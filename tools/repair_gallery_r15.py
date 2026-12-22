"""Reparte la malla existente según los huesos originales de Blender."""
import base64,json,struct,xml.etree.ElementTree as ET
from compression import zstd
from collections import Counter,defaultdict
from pathlib import Path
from build_gallery_r15 import ROOT,read

NAMES=["Madara","Pain","DemonioBlanco","Fana","Vanica","Zenon","Zabuza","Kimimaro","Kakuzu","Hidan","Deidara"]

def bone_label(bone,obj,y):
    if bone in ("Head","UpperTorso","LowerTorso") or bone.startswith(("Left","Right")) and " " not in bone:
        return bone
    b=bone.lower()
    if b in ("head","cabeza","cuello") or b.startswith("melena"): return "Head"
    if b in ("root","pelvis","pelvis","cadera"): return "LowerTorso"
    if b=="torso" and obj.lower().startswith(("skirt","belt","buckle")): return "LowerTorso"
    if b=="torso" and obj=="Torso" and y<.47: return "LowerTorso"
    if b in ("spine","torso"): return "UpperTorso"
    if b.startswith(("ala.","vuelo.")): return "UpperTorso"
    if b=="mane" and obj.startswith(("Nape","Cascade")): return "Head"
    if b in ("mantle","mane"):
        return "Head" if obj.lower() in ("ribbons","hair") else "LowerTorso"
    if b.startswith(("faldón","faldon")): return "LowerTorso"
    side="Left" if b.endswith(".l") or b.startswith("left ") else "Right" if b.endswith(".r") or b.startswith("right ") else ""
    if side and b.endswith(" arm"):
        return side+("Hand" if y<.46 else "LowerArm" if y<.56 else "UpperArm")
    if side and b.endswith(" leg"):
        if obj.lower()=="belttail": return "LowerTorso"
        return side+("Foot" if y<.065 else "LowerLeg" if y<.20 else "UpperLeg")
    if side:
        if b.startswith(("upperarm","brazo")): return side+"UpperArm"
        if b.startswith(("forearm","antebrazo")): return side+"LowerArm"
        if b.startswith(("hand","mano")): return side+"Hand"
        if b.startswith(("thigh","muslo")): return side+"UpperLeg"
        if b.startswith(("shin","pierna")): return side+"LowerLeg"
        if b.startswith(("foot","pie")): return side+"Foot"
    return None

def generate(name,folder):
    rows,bones=json.loads((folder/(name+".json")).read_text())
    source=ROOT/f"art/Bosses/{name}/{name}MeshData.rbxmx"
    decode=read(source)
    root=ET.parse(source)
    count=next(int(i.find("./Properties/int64[@name='Value']").text) for i in root.findall(".//Item") if i.find("./Properties/string[@name='Name']").text=="MeshCount")
    meshes=[]
    for i in range(count):
        raw=decode("Mesh"+str(i)); nv,ni=struct.unpack_from("<II",raw)
        pts=[struct.unpack_from("<5f",raw,8+20*j) for j in range(nv)]
        idx=struct.unpack_from(f"<{ni}I",raw,8+nv*20)
        meshes.append((pts,idx))
    allp=[p for pts,_ in meshes for p in pts]
    lo=[min(p[i] for p in allp) for i in range(3)]
    hi=[max(p[i] for p in allp) for i in range(3)]
    h=hi[1]-lo[1]
    def normalized(p): return ((p[0]-(lo[0]+hi[0])/2)/h,(p[1]-lo[1])/h,(p[2]-(lo[2]+hi[2])/2)/h)
    def key(p): return tuple(round(x*10000) for x in p)
    labels=defaultdict(Counter)
    sleeve_keys=set()
    for obj,vertices in rows:
        for x,y,z,groups in vertices:
            weights=Counter()
            for bone,w in groups:
                label=bone_label(bone,obj,y)
                if label: weights[label]+=w
            if name=="Hidan" and obj.startswith("Sleeve."):
                sleeve_keys.add(key((x,y,z)))
            if weights:
                labels[key((x,y,z))].update(weights)
    grid=defaultdict(list)
    for k,c in labels.items(): grid[tuple(v//10 for v in k)].append((k,c))
    def label(p):
        k=key(normalized(p))
        if k in labels:
            c=labels[k]
            return {n:w/sum(c.values()) for n,w in c.items()}
        cell=tuple(v//10 for v in k)
        best=None; dist=26**2
        for dx in (-1,0,1):
            for dy in (-1,0,1):
                for dz in (-1,0,1):
                    for q,l in grid.get((cell[0]+dx,cell[1]+dy,cell[2]+dz),()):
                        d=sum((a-b)**2 for a,b in zip(k,q))
                        if d<dist: dist,best=d,l
        if best:
            return {n:w/sum(best.values()) for n,w in best.items()}
        return None
    parts=defaultdict(list)
    cuts=defaultdict(list)
    misses=0
    for pts,idx in meshes:
        vl=[label(p) for p in pts]
        for i in range(0,len(idx),3):
            ids=idx[i:i+3]; names=[vl[j] for j in ids if vl[j]]
            if not names:
                if name=="DemonioBlanco":
                    parts["UpperTorso"].append([pts[j] for j in ids])
                    continue
                misses+=1
                continue
            # Recortar en la frontera de pesos evita asignar triángulos enteros al codo equivocado.
            weights=[vl[j] or {} for j in ids]
            candidates=set().union(*(w.keys() for w in weights))
            if len(candidates)==1:
                parts[next(iter(candidates))].append([pts[j] for j in ids])
                continue
            initial=[(pts[j],w) for j,w in zip(ids,weights)]
            if name=="Hidan" and len(candidates)==2 and sum(key(normalized(pts[j])) in sleeve_keys for j in ids)>=2:
                aa,bb=sorted(candidates)
                for (p,wp),(q,wq) in zip(initial,initial[1:]+initial[:1]):
                    a=wp.get(aa,0)-wp.get(bb,0)
                    b=wq.get(aa,0)-wq.get(bb,0)
                    if a*b<0:
                        t=a/(a-b)
                        cuts[(aa,bb)].append(tuple(x+(y-x)*t for x,y in zip(p,q)))
            for target in sorted(candidates):
                poly=initial
                for other in sorted(candidates-{target}):
                    result=[]
                    if not poly: break
                    if target>other and all(abs(w.get(target,0)-w.get(other,0))<1e-10 for _,w in poly):
                        poly=[]
                        break
                    for (a,wa),(b,wb) in zip(poly,poly[1:]+poly[:1]):
                        da=wa.get(target,0)-wa.get(other,0)
                        db=wb.get(target,0)-wb.get(other,0)
                        if da>=0: result.append((a,wa))
                        if da*db<0:
                            t=da/(da-db)
                            pos=tuple(x+(y-x)*t for x,y in zip(a,b))
                            w={n:wa.get(n,0)+(wb.get(n,0)-wa.get(n,0))*t for n in candidates}
                            result.append((pos,w))
                    poly=result
                for k in range(1,len(poly)-1):
                    tri=[poly[j][0] for j in (0,k,k+1)]
                    if len(set(p[:3] for p in tri))==3: parts[target].append(tri)
    # Una unión interior de tela cubre el brazo al flexionar el codo de Hidan.
    if name=="Hidan":
        uv=(1.5/8,1-.5/8)
        for side,x in (("Left",2.871855),("Right",-1.29996)):
            z=.349272
            y=4.795722
            w,d,r=.71,.80,.075
            outline=[(-w+r,-d),(w-r,-d),(w,-d+r),(w,d-r),
                     (w-r,d),(-w+r,d),(-w,d-r),(-w,-d+r)]
            rings=[[(x+u,y+dy,z+v,*uv) for u,v in outline] for dy in (-.33,.33)]
            faces=[(rings[0][0],rings[0][i],rings[0][i+1]) for i in range(1,7)]
            faces += [(rings[1][0],rings[1][i+1],rings[1][i]) for i in range(1,7)]
            for i in range(8):
                j=(i+1)%8
                faces.extend([(rings[0][i],rings[1][i],rings[1][j]),
                              (rings[0][i],rings[1][j],rings[0][j])])
            parts[side+"UpperArm"].extend(faces)
    order=["LowerTorso","UpperTorso","Head"]+[s+p for s in ("Left","Right") for p in ("UpperArm","LowerArm","Hand","UpperLeg","LowerLeg","Foot")]
    missing=[p for p in order if not parts[p]]
    print(name,"faltantes",missing,"caras sin asignar",misses,flush=True)
    if missing or misses: return False
    # Se conservan los pivotes anteriores salvo donde existe un hueso original equivalente.
    old=ET.parse(ROOT/f"art/Bosses/{name}/R15/{name}R15MeshData.rbxmx")
    vals={i.find("./Properties/string[@name='Name']").text:i.find("./Properties/string[@name='Value']").text for i in old.findall(".//Item") if i.get("class")=="StringValue"}
    layout=json.loads(vals["R15"])
    def toworld(p): return [(p[0]*h+(lo[0]+hi[0])/2),p[1]*h+lo[1],p[2]*h+(lo[2]+hi[2])/2]
    for row in layout:
        part=row[0]
        candidates={"LowerTorso":["Root","Pelvis","Pelvis"],"UpperTorso":["Spine","Torso"],"Head":["Head","Cabeza"]}.get(part,[])
        for side,suffix in (("Left",".L"),("Right",".R")):
            if part.startswith(side):
                kind=part[len(side):]
                candidates=[v+suffix for v in {"UpperArm":["UpperArm","Brazo"],"LowerArm":["Forearm","Antebrazo"],"Hand":["Hand","Mano"],"UpperLeg":["Thigh","Muslo"],"LowerLeg":["Shin","Pierna"],"Foot":["Foot","Pie"]}[kind]]
                candidates+= [side+" "+{"UpperArm":"Arm","UpperLeg":"Leg","LowerArm":"Arm","Hand":"Arm","LowerLeg":"Leg","Foot":"Leg"}[kind]] if name=="Zenon" else []
        pivot=next((bones[k] for k in candidates if k in bones),None)
        if pivot and name!="Zenon": row[3:6]=toworld(pivot)
    write_asset(name,parts,layout,decode)
    return True

def write_asset(name,parts,layout,decode):
    order=["LowerTorso","UpperTorso","Head"]+[s+p for s in ("Left","Right") for p in ("UpperArm","LowerArm","Hand","UpperLeg","LowerLeg","Foot")]
    assert all(parts.get(p) for p in order)
    doc=ET.Element("roblox",version="4")
    def item(parent,cls,key,value=None):
        obj=ET.SubElement(parent,"Item",{"class":cls})
        props=ET.SubElement(obj,"Properties")
        ET.SubElement(props,"string",name="Name").text=key
        if value is not None: ET.SubElement(props,"int64" if cls=="IntValue" else "string",name="Value").text=str(value)
        return obj
    dest=item(doc,"Folder",name+"R15")
    def encode(key,raw):
        data=base64.b64encode(zstd.compress(raw,level=14)).decode()
        chunks=[data[i:i+88000] for i in range(0,len(data),88000)]
        for i,chunk in enumerate(chunks): item(dest,"StringValue",f"{key}_{i}",chunk)
        item(dest,"IntValue",key+"Count",len(chunks))
    encode("Atlas",decode("Atlas"))
    mapping=[]
    for part in order:
        for start in range(0,len(parts[part]),5400):
            faces=parts[part][start:start+5400]
            vertices={}
            indices=[vertices.setdefault(struct.pack("<5f",*p),len(vertices)) for tri in faces for p in tri]
            encode("Mesh"+str(len(mapping)),struct.pack("<II",len(vertices),len(indices))+b"".join(vertices)+struct.pack(f"<{len(indices)}I",*indices))
            mapping.append(part)
    item(dest,"IntValue","MeshCount",len(mapping))
    item(dest,"StringValue","R15",json.dumps(layout,separators=(",",":")))
    item(dest,"StringValue","Parts",json.dumps(mapping,separators=(",",":")))
    ET.ElementTree(doc).write(ROOT/f"art/Bosses/{name}/R15/{name}R15MeshData.rbxmx",encoding="utf-8")
    return True
if __name__=="__main__":
    import os,subprocess,tempfile
    blender=os.getenv("BLENDER_EXE","C:/Program Files/Blender Foundation/Blender 5.3/blender.exe")
    with tempfile.TemporaryDirectory() as tmp:
        subprocess.run([blender,"-b","--python-exit-code","1","-P",str(ROOT/"tools/export_gallery_bones.py")],env={**os.environ,"R15_AUDIT_DIR":tmp},stdout=subprocess.DEVNULL,check=True)
        import sys
        for name in sys.argv[1:] or NAMES: generate(name,Path(tmp))
