"""Control de los archivos de intercambio y de la hoja durante la locomoción."""
import bpy
import math
import sys
from pathlib import Path
from mathutils.bvhtree import BVHTree

folder = Path(__file__).resolve().parents[1]/"art/Bosses/Kimimaro"


def load(path):
    if path.suffix==".blend":
        bpy.ops.wm.open_mainfile(filepath=str(path))
    else:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        if path.suffix==".fbx":
            bpy.ops.import_scene.fbx(filepath=str(path),use_anim=True,anim_offset=0)
        else:
            bpy.ops.import_scene.gltf(filepath=str(path),disable_bone_shape=True)
    sc = bpy.context.scene
    rig, = [o for o in sc.objects if o.type=="ARMATURE"]
    parts = [o for o in sc.objects if o.type=="MESH"]
    assert len(rig.data.bones)==17
    groups = set()
    for ob in parts:
        assert ob.data.uv_layers.active and ob.find_armature()==rig,ob.name
        for v in ob.data.vertices:
            assert abs(sum(g.weight for g in v.groups)-1)<.0001 and len(v.groups)<=4,ob.name
            groups.update(ob.vertex_groups[g.group].name for g in v.groups if g.weight>.0001)
    assert set(rig.data.bones.keys())==groups
    images = {n.image for o in parts for mat in o.data.materials for n in mat.node_tree.nodes if n.type=="TEX_IMAGE" and n.image}
    assert images and all(im.size[0]==1024 for im in images)
    triangles = sum(len(o.data.loop_triangles) for o in parts)
    print(path.name, "meshes",len(parts),"tris",triangles,"bones",len(groups),"images",len(images),"clips",
          [(a.name,tuple(a.frame_range)) for a in bpy.data.actions][:3],flush=True)
    if path.parent.name=="Animaciones":
        assert rig.animation_data and rig.animation_data.action
        assert round(rig.animation_data.action.frame_range[1]-rig.animation_data.action.frame_range[0])==(24 if path.stem=="Run_Ninja" else 40)
    return sc,rig,parts


def check_blade():
    sc,rig,parts = load(folder/"Motion/KimimaroMotion.blend")
    for action in bpy.data.actions:
        rig.animation_data_create()
        rig.animation_data.action = action
        rig.animation_data.action_slot = action.slots[0]
        collisions = {}
        lowest = 20
        for f in range(1,int(action.frame_range[1])+1):
            sc.frame_set(f)
            graph = bpy.context.evaluated_depsgraph_get()
            blade = sc.objects[bladeName]
            tree = BVHTree.FromObject(blade,graph)
            lowest = min(lowest,min(v.co.z for v in blade.evaluated_get(graph).data.vertices))
            for obj in parts:
                if obj.name in (bladeName,"Arm"+bladeName[-2:]): continue
                if tree.overlap(BVHTree.FromObject(obj,graph)):
                    collisions.setdefault(obj.name,[]).append(f)
        print(action.name,"lowest",round(lowest,3),"overlaps",collisions,flush=True)


if __name__=="__main__":
    if "--quick" not in sys.argv:
        for filename in ["Kimimaro.blend","Kimimaro.glb","Kimimaro.fbx","Motion/Animaciones/Walk_Agile.fbx","Motion/Animaciones/Run_Ninja.fbx"]:
            load(folder/filename)
    for bladeName in ['BoneBlade.L','BoneBlade.R']:
        check_blade()



