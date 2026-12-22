"""Inspecciona una exportación GLB de Tripo y genera vistas locales."""
import sys
from pathlib import Path
import bpy
from mathutils import Vector

args=sys.argv[sys.argv.index("--")+1:]
source=Path(args[0]).resolve()
out=source.parent
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(source))
meshes=[o for o in bpy.context.scene.objects if o.type=="MESH"]
points=[o.matrix_world @ Vector(p) for o in meshes for p in o.bound_box]
lo=Vector(tuple(min(p[i] for p in points) for i in range(3)))
hi=Vector(tuple(max(p[i] for p in points) for i in range(3)))
center=(lo+hi)/2
size=hi-lo
print("BOUNDS",tuple(lo),tuple(hi),"SIZE",tuple(size),flush=True)
for o in meshes:
    print("MESH",o.name,len(o.data.vertices),len(o.data.polygons),
          [m.name for m in o.data.materials if m],flush=True)
scene=bpy.context.scene
scene.world=bpy.data.worlds.new("World")
scene.world.color=(.18,.18,.18)
scene.render.engine="BLENDER_WORKBENCH"
scene.display.shading.light="STUDIO"
scene.display.shading.color_type="TEXTURE"
scene.display.shading.show_cavity=True
scene.display.shading.cavity_type="BOTH"
scene.display.shading.show_shadows=True
cam=bpy.data.objects.new("ReviewCamera",bpy.data.cameras.new("ReviewCamera"))
scene.collection.objects.link(cam)
scene.camera=cam
cam.data.type="ORTHO"
cam.data.ortho_scale=max(size)*1.23
scene.render.resolution_x=720
scene.render.resolution_y=840
scene.render.resolution_percentage=100
for name,direction in [("Front",(0,-1,.08)),("Quarter",(0.65,-1,.22)),("Back",(.45,1,.12))]:
    cam.location=center+Vector(direction)*max(size)*3
    cam.rotation_euler=(center-cam.location).to_track_quat("-Z","Y").to_euler()
    scene.render.filepath=str(out/("Tripo"+name+".png"))
    bpy.ops.render.render(write_still=True)
