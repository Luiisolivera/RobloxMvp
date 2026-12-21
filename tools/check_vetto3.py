"""Reimportación de los ocho FBX y evaluación de las poses."""
import bpy,json,sys,numpy as np
from pathlib import Path
from mathutils import Vector
from mathutils.kdtree import KDTree
out=Path(__file__).resolve().parents[1]/'art'/'Personajes'/'Vetto'/'Fase3'
r=json.loads((out/'Rig.json').read_text())
bpy.ops.wm.open_mainfile(filepath=str(out/'Vetto_Fase3.blend'))
rig=bpy.data.objects['Vetto']
sc=bpy.context.scene
def points(obs):
    dg=bpy.context.evaluated_depsgraph_get()
    return [e.matrix_world@v.co for o in obs for e in [o.evaluated_get(dg)] for v in e.data.vertices]
samples={'Vetto_Fase3':1,'Idle':24,'Walk':8,'Run':8,'Attack1':17,'Attack2':38,'Damage':5,'Death':57}
refs={};checks={};poses={}
obs=[o for o in sc.objects if o.type=='MESH']
assert len(obs)==268
for n,k in samples.items():
    frames=[1] if n not in r['frames'] else [1,k,r['frames'][n]]
    if len(frames)>1:
        a=bpy.data.actions[n];rig.animation_data.action=a;rig.animation_data.action_slot=a.slots[0]
    refs[n]=[]
    for f in frames:
        sc.frame_set(f);refs[n].append(points(obs))
    if n in ['Idle','Walk','Run']:
        assert max((p-q).length for p,q in zip(refs[n][0],refs[n][-1]))<.0001
def dist(ps,qs):
    tree=KDTree(len(qs))
    for i,p in enumerate(qs):tree.insert(p,i)
    tree.balance()
    return max(tree.find(p)[2] for p in ps)
for n,k in samples.items():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc=bpy.context.scene;sc.render.fps=30
    path=out/('Animaciones' if n in r['frames'] else '')/(n+'.fbx')
    bpy.ops.wm.fbx_import(filepath=str(path),anim_offset=0)
    rig,=[o for o in sc.objects if o.type=='ARMATURE']
    ob,=[o for o in sc.objects if o.type=='MESH']
    assert len(ob.data.loop_triangles)==15750 and ob.data.uv_layers
    assert {b.name:b.parent.name if b.parent else None for b in rig.data.bones}==r['parents']
    assert all(1<=len(v.groups)<=4 and abs(sum(g.weight for g in v.groups)-1)<.001 for v in ob.data.vertices)
    imgs=[i for i in bpy.data.images if i.size[0]==256]
    assert imgs
    if n in r['frames']:
        lo,hi=rig.animation_data.action.frame_range
        assert int(hi-lo+1)==r['frames'][n]
        fs=[lo,lo+k-1,hi]
    else:fs=[1]
    errors=[]
    for f,ps in zip(fs,refs[n]):
        sc.frame_set(round(f));qs=points([ob])
        errors.append(max(dist(ps,qs),dist(qs,ps)))
    mins=[];maxs=[]
    for f in range(round(fs[0]),round(fs[-1])+1):
        sc.frame_set(f)
        ev=ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
        co=np.empty(3*len(ev.data.vertices),dtype=np.float32);ev.data.vertices.foreach_get('co',co)
        coords=co.reshape(-1,3)@np.array(ev.matrix_world)[:3,:3].T+np.array(ev.matrix_world.translation)
        assert np.isfinite(coords).all()
        mins.append(float(coords[:,2].min()));maxs.append(float(coords[:,2].max()))
    checks[n]=dict(frames=len(mins),maxError=max(errors),floor=[min(mins),max(mins)],height=max(maxs),bones=22)
    print(n,checks[n],flush=True)
(out/'Pruebas.json').write_text(json.dumps(checks,indent=2))
assert max(v['maxError'] for v in checks.values())<.001

