"""Reimporta el FBX y compara las vistas con el rig animado en Blender."""
from pathlib import Path
import bpy
from mathutils import Vector
from math import radians
out = Path(__file__).resolve().parents[1]/"art/Bosses/Eso/R15"
assert bpy.app.background
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=str(out/"EsoR15.fbx"),use_anim=False)
meshes = [o for o in bpy.context.scene.objects if o.type=="MESH"]
assert len(meshes)==15 and all(o.data.uv_layers and o.vertex_groups for o in meshes)
rig, = [o for o in bpy.context.scene.objects if o.type=="ARMATURE"]
assert len(rig.data.bones)==17
print("FBX",len(meshes),sum(len(o.data.loop_triangles) for o in meshes),[tuple(i.size) for i in bpy.data.images])
bpy.ops.wm.open_mainfile(filepath=str(out/"Motion/EsoR15Motion.blend"))
scene = bpy.context.scene
rig = bpy.data.objects["EsoR15"]
original = [o for o in scene.objects if o.type=="MESH"]
assert len(original)==15 and all(all(len(v.groups)==1 for v in o.data.vertices) for o in original)
assert all(len(i.packed_files) for i in bpy.data.images if i.name.startswith("EsoAtlas"))
for i,(angle,clip,f) in enumerate([(0,None,1),(35,None,1),(159,None,1),(-27,"WingKing",11)]):
    if clip:
        action = bpy.data.actions[clip]
        rig.animation_data_create()
        rig.animation_data.action = action
        rig.animation_data.action_slot = action.slots[0]
        scene.frame_set(f)
    graph = bpy.context.evaluated_depsgraph_get()
    for obj in original:
        mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(graph))
        new = bpy.data.objects.new(obj.name+"Review",mesh)
        scene.collection.objects.link(new)
        new.rotation_euler.z = radians(angle)
        new.location = ([-11,-4,3,11][i],0,-3.03 if clip else 0)
for o in original: o.hide_render = True
cam = bpy.data.cameras.new("Review")
scene.camera = bpy.data.objects.new("Review",cam)
scene.collection.objects.link(scene.camera)
scene.camera.location = (0,-54,5)
scene.camera.rotation_euler = Vector((0,54,-3.55)).to_track_quat("-Z","Y").to_euler()
cam.type = "ORTHO"
cam.ortho_scale = 31.5
scene.render.resolution_x = 1890
scene.render.resolution_y = 630
scene.render.resolution_percentage = 100
scene.world = bpy.data.worlds.new("Studio")
scene.world.color = (.9,.91,.94)
scene.display.shading.background_type = "WORLD"
scene.render.film_transparent = False
scene.display.shading.light = "FLAT"
scene.display.shading.show_cavity = False
scene.render.filepath = str(out/"EsoReview.png")
bpy.ops.render.render(write_still=True)
