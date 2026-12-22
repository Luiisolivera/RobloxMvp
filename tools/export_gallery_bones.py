"""Extrae coordenadas, pesos y pivotes de los originales para la galería R15."""
import bpy,json,os
from pathlib import Path
root=Path.cwd()
out=Path(os.environ["R15_AUDIT_DIR"])
names=["Madara","DemonioBlanco","Pain","Fana","Vanica","Zenon","Zabuza","Kimimaro","Kakuzu","Hidan","Deidara"]
for name in names:
    file=root/"art/Bosses"/name/({"Pain":"PainTendo.blend","Vanica":"Vanica_R6.blend","Zenon":"Zenon_R6.blend"}.get(name,name+".blend"))
    if name=="Madara": file=root/"art/Bosses/Madara/Fase3/Madara_Fase3.blend"
    bpy.ops.wm.open_mainfile(filepath=str(file))
    graph=bpy.context.evaluated_depsgraph_get()
    scene=bpy.context.scene
    candidates=next(c for c in scene.collection.children if c.name.startswith("01 ")).all_objects if name=="Vanica" else scene.objects
    objects=[]
    for o in candidates:
        if o.type!="MESH" or o.hide_render: continue
        if name=="Madara" and not o.vertex_groups: continue
        ev=o.evaluated_get(graph)
        me=ev.data
        coords=[ev.matrix_world @ v.co for v in me.vertices]
        groups=[[(o.vertex_groups[g.group].name,g.weight) for g in v.groups if g.group<len(o.vertex_groups)] for v in me.vertices]
        if name=="Pain":
            def side(x): return "Left" if x>=0 else "Right"
            if o.name.startswith("Pain Tendo"):
                parent=list(range(len(me.vertices)))
                def find(i):
                    while parent[i]!=i:
                        parent[i]=parent[parent[i]]
                        i=parent[i]
                    return i
                for edge in me.edges:
                    a,b=map(find,edge.vertices)
                    parent[a]=b
                components={}
                for i,p in enumerate(coords): components.setdefault(find(i),[]).append(i)
                groups=[[] for _ in coords]
                for ids in components.values():
                    ps=[coords[i] for i in ids]
                    cx=sum(p.x for p in ps)/len(ps)
                    cz=sum(p.z for p in ps)/len(ps)
                    top=max(p.z for p in ps)
                    if top>8.7 or (cz>7.4 and abs(cx)<1.9):
                        for i in ids: groups[i]=[("Head",1)]
                    elif abs(cx)>1.65 and cz>4.4:
                        for i in ids:
                            p=coords[i]
                            d=abs(p.x)
                            label=side(p.x)+("Hand" if d>4.25 else "LowerArm" if d>3.1 else "UpperArm")
                            groups[i]=[(label,1)]
                    else:
                        label=(side(cx)+("LowerLeg" if cz<2.3 else "UpperLeg")) if cz<3.5 and abs(cx)>.35 else ("LowerTorso" if cz<4.7 else "UpperTorso")
                        for i in ids: groups[i]=[(label,1)]
            else:
                n=o.name.lower()
                if n.startswith(("wrist","hand","finger","thumb")): label=side(coords[0].x)+"Hand"
                elif n.startswith(("sandal","wrapped ankle","ankle binding","toe")): label=side(coords[0].x)+"Foot"
                else: label="Head"
                groups=[[(label,1)] for _ in coords]
        objects.append((o.name,coords,groups))
    allp=[p for _,coords,_ in objects for p in coords]
    lo=[min(p[i] for p in allp) for i in range(3)]
    hi=[max(p[i] for p in allp) for i in range(3)]
    h=hi[2]-lo[2]
    def norm(p):
        return [round((p.x-(lo[0]+hi[0])/2)/h,6),round((p.z-lo[2])/h,6),round((-p.y+(lo[1]+hi[1])/2)/h,6)]
    rows=[[obj,[[*norm(p),g] for p,g in zip(coords,groups)]] for obj,coords,groups in objects]
    rigs=[o for o in scene.objects if o.type=="ARMATURE"]
    bones={}
    for rig in rigs:
        for bone in rig.pose.bones:
            bones[bone.name]=norm(rig.matrix_world @ bone.head)
    (out/(name+".json")).write_text(json.dumps([rows,bones],separators=(",",":")))
    print("EXPORTED",name,flush=True)
