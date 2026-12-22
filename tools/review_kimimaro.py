"""Vistas de revisión con el modelo deformado y su atlas real."""
import math
import sys
from pathlib import Path
import bpy
from mathutils import Vector

folder = Path(bpy.data.filepath).parent
if folder.name=="Motion": folder=folder.parent
sc = bpy.context.scene
cam = bpy.data.cameras.new("Review")
camera = bpy.data.objects.new("Review",cam)
sc.collection.objects.link(camera)
sc.camera = camera
cam.type = "ORTHO"
sc.world = bpy.data.worlds.new("Studio")
sc.world.color = (.75,.79,.82)
sc.display.shading.background_type = "WORLD"
sc.display.shading.studio_light = "paint.sl"
sc.display.render_aa = "8"
sc.render.resolution_percentage = 100
sc.render.resolution_x = 540
sc.render.resolution_y = 720
sc.render.image_settings.file_format = "PNG"
sc.render.image_settings.color_mode = "RGB"

def view(name,angle,elev=.09,height=4.72,scale=10.62,render=True):
    axis = Vector((math.sin(angle),-math.cos(angle),elev)).normalized()
    camera.location = axis*23+Vector((0,0,height))
    camera.rotation_euler = (-axis).to_track_quat("-Z","Y").to_euler()
    cam.ortho_scale = scale
    sc.render.filepath = str(folder/(name+".png"))
    if render:
        bpy.ops.render.render(write_still=True)

def compare():
    sc.render.resolution_x,sc.render.resolution_y = 1280,720
    sc.render.fps = 30
    sc.frame_start,sc.frame_end = 1,120
    rig = next(o for o in sc.objects if o.type=="ARMATURE")
    bpy.ops.object.select_all(action="DESELECT")
    for obj in sc.objects:
        if obj==rig or obj.parent==rig:
            obj.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.duplicate()
    runner = bpy.context.active_object
    for actor,x,angle,name,cycles in [(rig,-5.95,-.54,"Walk_Agile",3),(runner,6,-1.05,"Run_Ninja",5)]:
        actor.location.x = x
        actor.rotation_euler.z = angle
        actor.animation_data_clear()
        track = actor.animation_data_create().nla_tracks.new()
        strip = track.strips.new(name,1,bpy.data.actions[name])
        strip.repeat = cycles
    sc.frame_set(10)
    view("Comparison",0,.105,5.36,24.6)
    if "--video" in sys.argv:
        sc.render.image_settings.media_type = "VIDEO"
        sc.render.image_settings.file_format = "FFMPEG"
        sc.render.ffmpeg.format = "MPEG4"
        sc.render.ffmpeg.codec = "H264"
        sc.render.ffmpeg.constant_rate_factor = "HIGH"
        sc.render.filepath = str(folder/"Motion/Comparison.mp4")
        bpy.ops.render.render(animation=True)

if "--compare" in sys.argv:
    compare()
elif "Motion" in bpy.data.filepath:
    rig = next(o for o in sc.objects if o.type=="ARMATURE")
    for name,frame in [("Walk_Agile",1),("Run_Ninja",10)]:
        action = bpy.data.actions[name]
        rig.animation_data_create()
        rig.animation_data.action = action
        rig.animation_data.action_slot = action.slots[0]
        sc.frame_set(frame)
        view(name,1.06,height=5,scale=13)
else:
    view("Front",0)
    view("ThreeQuarter",.69,scale=12.52)
    view("Back",math.pi+.19)



