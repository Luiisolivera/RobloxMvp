"""Abrir Jogo_V2.blend en Blender background. Comprueba las exportaciones en escenas temporales."""
from pathlib import Path
import bpy, json
from mathutils.kdtree import KDTree
from mathutils import Matrix
out=Path(bpy.data.filepath).parent
assert bpy.app.background and Path(bpy.data.filepath).name=='Jogo_V2.blend'
sc=bpy.context.scene
rig=bpy.data.objects['Jogo']
assert len(rig.data.bones)==19 and not rig.animation_data.action
assert bpy.data.images['Jogo_Albedo'].packed_file
def positions(scene,staff=False):
    graph=bpy.context.evaluated_depsgraph_get()
    obs=[o for o in scene.objects if o.type=='MESH' and (o.parent and o.parent.name=='Agarre')!=True]
    points=[]
    for ob in obs:
        ev=ob.evaluated_get(graph)
        points.extend(ev.matrix_world@v.co for v in ev.data.vertices)
    return points
keys={'Idle':22,'Caminar':9,'Ataque':19,'Impacto':4}
ref={'Jogo_V2':[positions(sc)]}
for n,mid in keys.items():
    a=bpy.data.actions[n];rig.animation_data.action=a;rig.animation_data.action_slot=a.slots[0]
    ref[n]=[]
    for f in [1,mid,int(a.frame_range[1])]:
        sc.frame_set(f);ref[n].append(positions(sc))
def difference(ps,qs):
    kd=KDTree(len(qs))
    for i,p in enumerate(qs):kd.insert(p,i)
    kd.balance()
    return max(kd.find(p)[2] for p in ps)
report={}
for n in ['Jogo_V2','Baston',*keys]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc=bpy.context.scene;sc.render.fps=30
    path=out/('Animaciones' if n in keys else '')/(n+'.fbx')
    bpy.ops.wm.fbx_import(filepath=str(path),anim_offset=0)
    obs=[o for o in sc.objects if o.type=='MESH']
    rigs=[o for o in sc.objects if o.type=='ARMATURE']
    bones=len(rigs[0].data.bones) if rigs else 0
    tris=sum(len(f.vertices)-2 for o in obs for f in o.data.polygons)
    tex=[(im.name,tuple(im.size)) for im in bpy.data.images if im.type=='IMAGE']
    print('IMPORT',n,len(obs),bones,tris,tex,flush=True)
    values=dict(meshes=len(obs),bones=bones,triangles=tris,images=tex)
    report[n]=values
    assert all(o.data.uv_layers and all(v.normal.length>.97 for v in o.data.vertices) for o in obs)
    if n=='Baston':continue
    assert all(all(1<=len(v.groups)<=4 and abs(sum(g.weight for g in v.groups)-1)<.001 for v in o.data.vertices) for o in obs)
    if n in keys:
        a=rigs[0].animation_data.action;lo,hi=a.frame_range
        values['range']=[lo,hi]
        frames=[lo,lo+keys[n]-1,hi]
    else:frames=[1]
    values['error']=[]
    for f,reference in zip(frames,ref[n]):
        sc.frame_set(round(f));ps=positions(sc)
        err=max(difference(ps,reference),difference(reference,ps))
        values['error'].append(err)
        print('SHAPE',n,f,len(ps),err,max(p.z for p in ps),flush=True)
(out/'Reimportacion.json').write_text(json.dumps(report,indent=2,ensure_ascii=False),encoding='utf8')
assert all(max(v.get('error',[0]))<.001 for v in report.values())

