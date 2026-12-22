"""Comprueba contacto entre las piezas del rig en todas las poses muestreadas."""
import bpy
from pathlib import Path
import sys
fox="--fox" in sys.argv
from mathutils.bvhtree import BVHTree

for name,group in [('NAR_FoxyNinja','Characters')] if fox else [('JJK_Vessel','Characters'),('JJK_VesselCloak','Skins')]:
    base=Path(__file__).resolve().parents[1]/'art'/group/('NAR_FoxNinja' if fox else name)
    bpy.ops.wm.open_mainfile(filepath=str(base/(name+'.blend')))
    trees={o.name:BVHTree.FromObject(o,bpy.context.evaluated_depsgraph_get()) for o in bpy.context.scene.objects if o.type=='MESH'}
    islands=[k for k,t in trees.items() if not any(k!=n and t.overlap(u) for n,u in trees.items())]
    print(name,'sin contacto superficial',islands)
    bpy.ops.wm.open_mainfile(filepath=str(base/(name+'R15.blend')))
    scene=bpy.context.scene
    rig=bpy.data.objects['FoxRig' if fox else 'VesselRig']
    for action in list(bpy.data.actions):
        rig.animation_data.action=action
        gaps={}
        for f in range(1,int(action.frame_range.y)):
            scene.frame_set(f)
            trees={}
            for o in scene.objects:
                if o.type!='MESH':continue
                b=rig.pose.bones[o.name]
                world=b.matrix@b.bone.matrix_local.inverted()@o.matrix_world
                trees[o.name]=BVHTree.FromPolygons([world@v.co for v in o.data.vertices],[p.vertices[:] for p in o.data.polygons])
            assert len(trees)==15
            for key,t in trees.items():
                parent=rig.pose.bones[key].parent.name
                if parent in trees and not t.overlap(trees[parent]):
                    gaps.setdefault(key,[]).append(f)
        print(name,action.name,'sin contacto',gaps)
