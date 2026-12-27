"""Comprueba la geometría R15, las poses y los dos intercambios."""
import bpy,json,bmesh
from pathlib import Path
from mathutils.bvhtree import BVHTree
from mathutils import Vector

base=Path(__file__).resolve().parents[3]/'art/Skins/Bc_WindSpirit_AlternateForm'
file=base/'R15/Bc_WindSpirit_AlternateFormR15.blend'
bpy.ops.wm.open_mainfile(filepath=str(file))
scene=bpy.context.scene
rig=bpy.data.objects['Bc_WindSpirit_AlternateFormRig']
parts={o.name:o for o in scene.objects if o.type=='MESH'}
assert len(parts)==15
report=dict(reference='Reference.png',version=bpy.app.version_string,axes='Blender -Y, Z arriba. Roblox -Z, Y arriba. Escala del cuerpo original, 6 studs sin corona.',accessories='Grimorio cerrado en LowerTorso, ala y capa en UpperTorso, media corona en Head. Bordados y cara proyectados desde la lámina.',objects=len(parts),materials=1,triangles=0,clips={},imports={})
def bounds(objects):
    coords=[obj.matrix_world@v.co for obj in objects for v in obj.data.vertices]
    return [min(p[i] for p in coords) for i in range(3)]+[max(p[i] for p in coords) for i in range(3)]
original=bounds(parts.values())
report['height']=round(original[5]-original[2],4)
report['source']='art/Characters/BC_WindSpirit/BC_WindSpirit.blend'
for k,o in parts.items():
    bm=bmesh.new()
    bm.from_mesh(o.data)
    assert all(e.is_manifold for e in bm.edges),k
    assert all(f.calc_area()>1e-12 for f in bm.faces),k
    bm.free()
    assert all(0<=v<=1 for uv in o.data.uv_layers.active.data for v in uv.uv)
    report['triangles']+=len(o.data.loop_triangles)
    assert (o.location-rig.data.bones[k].head_local).length<.001
for action in list(bpy.data.actions):
    rig.animation_data.action=action
    gaps={}
    for f in range(1,int(action.frame_range.y)+1):
        scene.frame_set(f)
        graph=bpy.context.evaluated_depsgraph_get()
        trees={}
        for k,o in parts.items():
            data=o.evaluated_get(graph).data
            trees[k]=BVHTree.FromPolygons([o.matrix_world@v.co for v in data.vertices],[p.vertices[:] for p in data.polygons])
        for k,tree in trees.items():
            parent=rig.data.bones[k].parent.name
            if parent in trees and not tree.overlap(trees[parent]):gaps.setdefault(k,[]).append(f)
    report['clips'][action.name]=dict(frames=f,gaps=gaps)
keys=set(parts)
for ext in ('glb','fbx'):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    imp=bpy.ops.import_scene.gltf if ext=='glb' else bpy.ops.import_scene.fbx
    imp(filepath=str(file.with_suffix('.'+ext)))
    objs=[o for o in bpy.context.scene.objects if o.type=='MESH' and o.find_armature()]
    assert {o.name for o in objs}==keys
    assert all(o.data.uv_layers and o.active_material for o in objs)
    err=max(abs(x-y) for x,y in zip(original,bounds(objs)))
    report['imports'][ext]=dict(parts=len(objs),boundsError=round(err,6),images=[i.name for i in bpy.data.images if i.size[0]==1024])
(base/'Review.json').write_text(json.dumps(report,indent=2,ensure_ascii=False),encoding='utf8')
print('@@JSON@@'+json.dumps({'ok':True,**report}))
