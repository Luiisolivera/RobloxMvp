"""Vista previa de las acciones del archivo entregado."""
import bpy,math,sys,json
from pathlib import Path
from mathutils import Vector
from math import cos,sin,pi,radians
out=Path(__file__).resolve().parents[1]/'art/Personajes/Madara/Fase3'
assert bpy.app.background
bpy.ops.wm.open_mainfile(filepath=str(out/'Madara_Fase3.blend'))
sc=bpy.context.scene
rig=bpy.data.objects['Madara']
fx=bpy.data.collections['07 • VFX | Preview']
fx.hide_viewport=False;fx.hide_render=False
sc.world.color=(.105,.096,.14)
sc.render.engine='CYCLES';sc.cycles.samples=2;sc.cycles.max_bounces=0;sc.cycles.use_denoising=False
sc.cycles.transparent_max_bounces=24
sc.render.film_transparent=False
for m in bpy.data.materials:
    if not m.name.startswith('Pigment'):continue
    nt=m.node_tree;output=next(n for n in nt.nodes if n.type=='OUTPUT_MATERIAL')
    geo=nt.nodes.new('ShaderNodeNewGeometry');dot=nt.nodes.new('ShaderNodeVectorMath');dot.operation='DOT_PRODUCT'
    dot.inputs[1].default_value=(-.39,-.69,.55);nt.links.new(geo.outputs['Normal'],dot.inputs[0])
    light=nt.nodes.new('ShaderNodeMath');light.operation='MULTIPLY_ADD';light.inputs[1].default_value=.43;light.inputs[2].default_value=.77
    nt.links.new(dot.outputs['Value'],light.inputs[0])
    emit=nt.nodes.new('ShaderNodeEmission');emit.inputs[0].default_value=m.diffuse_color
    nt.links.new(light.outputs[0],emit.inputs[1]);nt.links.new(emit.outputs[0],output.inputs[0])
cam=bpy.data.cameras.new('Showcase');ob=bpy.data.objects.new('Camera',cam);sc.collection.objects.link(ob);sc.camera=ob
cam.type='ORTHO';cam.ortho_scale=11.8
sc.render.resolution_x=640;sc.render.resolution_y=640;sc.render.resolution_percentage=100
dur=json.loads((out/'Revision.json').read_text())['clips']
shots=[]
for name,angle,repeat in [('Idle',5,1),('Walk',33,2),('Run',56,3),('Attack1',42,1),('Attack2',-37,1),('PowerUp',5,1),('Damage',12,1),('Death',58,1)]:
    for _ in range(repeat):
        for f in range(1,dur[name]+1,2):shots.append((name,f,angle))
def setup(scene,*args):
    n,f,az=shots[scene.frame_current-1]
    for e in fx.children:
        e.hide_render=not (n=='PowerUp' and 21<=f<=65 and (e.name!='Aparicion' or 31<=f<=39))
    for o in fx.children['Aparicion'].objects:
        if o.type=='MESH':
            o.driver_remove('scale',0);o.driver_remove('scale',2)
            o.scale=(max(.01,(f-29)*.14),1,max(.01,(f-29)*.14))
    a=radians(az);el=radians(10 if n!='Death' else 23);k=min(1,max(0,(f-24)/24)) if n=='Death' else 0
    cam.ortho_scale=11.7+1.7*k
    ob.location=Vector((0,3*k,4.9-2.6*k))+25*Vector((sin(a)*cos(el),-cos(a)*cos(el),sin(el)))
    ob.rotation_euler=(pi/2-el,0,a)
    rig.update_tag()
samples=[]
for n,f,_ in shots:
    a=bpy.data.actions[n]
    rig.animation_data.action=a;rig.animation_data.action_slot=a.slots[0]
    sc.frame_set(f)
    samples.append([(p.rotation_quaternion.copy(),p.location.copy()) for p in rig.pose.bones])
rig.animation_data.action=None
for i,pose in enumerate(samples,1):
    for p,(q,loc) in zip(rig.pose.bones,pose):
        p.rotation_quaternion=q;p.location=loc
        p.keyframe_insert('rotation_quaternion',frame=i)
        if p.name=='Root':p.keyframe_insert('location',frame=i)

bpy.app.handlers.frame_change_pre.append(setup)
sc.frame_start=1;sc.frame_end=len(shots);sc.render.fps=15
if 'test' in sys.argv:
    for name,f in [('Idle',1),('Walk',1),('Attack1',17),('Run',7),('PowerUp',35),('Death',65)]:
        sc.frame_set(next(i+1 for i,(n,t,_) in enumerate(shots) if (name,f)==(n,t)))
        sc.render.filepath=str(out/(name+str(f)+'.png'));bpy.ops.render.render(write_still=True)
else:
    sc.render.image_settings.media_type='VIDEO';sc.render.image_settings.file_format='FFMPEG';sc.render.ffmpeg.format='MPEG4';sc.render.ffmpeg.codec='H264'
    sc.render.ffmpeg.audio_codec='NONE'
    sc.render.filepath=str(out/'Madara.mp4')
    bpy.ops.render.render(animation=True)
