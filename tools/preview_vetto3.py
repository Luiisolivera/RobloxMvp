import bpy,math
from pathlib import Path
from mathutils import Vector
out=Path(__file__).resolve().parents[1]/'art'/'Personajes'/'Vetto'/'Fase3'
bpy.ops.wm.open_mainfile(filepath=str(out/'Vetto_Fase3.blend'))
sc=bpy.context.scene
rig=bpy.data.objects['Vetto']
poses=[('Idle',23,15),('Walk',8,40),('Run',5,65),('Attack1',17,57),('Attack2',27,15),('Attack2',40,50),('Damage',5,28),('Death',59,72)]
sources=[o for o in sc.objects if o.type=='MESH']
for i,(n,f,angle) in enumerate(poses):
    a=bpy.data.actions[n];rig.animation_data.action=a;rig.animation_data.action_slot=a.slots[0]
    sc.frame_set(f)
    dg=bpy.context.evaluated_depsgraph_get()
    vs=[];fs=[];cs=[]
    for ob in sources:
        e=ob.evaluated_get(dg)
        j=len(vs)
        vs.extend([e.matrix_world@v.co for v in e.data.vertices])
        for poly in e.data.polygons:
            fs.append([k+j for k in poly.vertices])
            cs.append(e.data.materials[poly.material_index])
    me=bpy.data.meshes.new(n);me.from_pydata(vs,[],fs)
    mats=list(dict.fromkeys(cs))
    for m in mats:me.materials.append(m)
    for p,m in zip(me.polygons,cs):p.material_index=mats.index(m)
    o=bpy.data.objects.new(n,me);sc.collection.objects.link(o)
    o.rotation_euler.z=math.radians(angle)
    o.location=((i%4-1.5)*12+(3 if i==7 else 0),0,12 if i<4 else 0)
for o in sources:o.hide_render=True
cam=bpy.data.cameras.new('test');cam.type='ORTHO';cam.ortho_scale=48
o=bpy.data.objects.new('test',cam);sc.collection.objects.link(o);sc.camera=o
o.location=(0,-64,20);o.rotation_euler=(Vector((0,0,11))-o.location).to_track_quat('-Z','Y').to_euler()
ld=bpy.data.lights.new('test','SUN');ld.energy=2.3;ld.angle=.25
o=bpy.data.objects.new('l',ld);sc.collection.objects.link(o);o.rotation_euler=(.84,-.4,-.3)
sc.render.resolution_x=1400;sc.render.resolution_y=705;sc.render.resolution_percentage=100
sc.cycles.samples=2;sc.cycles.max_bounces=1
sc.render.filepath=str(out/'Poses.png')
bpy.ops.render.render(write_still=True)
