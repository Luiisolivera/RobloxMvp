# Cámara y luz de revisión.
scene.render.engine='CYCLES'
scene.cycles.samples=2
scene.cycles.use_denoising=True
scene.cycles.max_bounces=1
scene.world=bpy.data.worlds.new('Pearl')
scene.world.use_nodes=True
scene.world.node_tree.nodes['Background'].inputs[0].default_value=(.82,.86,.93,1)
scene.view_settings.view_transform='Standard'
op.object.light_add(type='SUN',rotation=(.7,-.45,-.3))
bpy.context.object.data.energy=1.45
bpy.context.object.data.angle=.3
op.object.camera_add()
cam=scene.camera=bpy.context.object
cam.data.type='ORTHO'
scene.render.resolution_percentage=100
def view(label,offset,size=600,width=7.65):
    cam.location=Vector(offset)+Vector((0,0,3.19))
    cam.rotation_euler=(-Vector(offset)).to_track_quat('-Z','Y').to_euler()
    cam.data.ortho_scale=width
    scene.render.resolution_x=scene.render.resolution_y=size
    scene.render.filepath=path(label+'.png')
    op.render.render(write_still=True)
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        area.spaces.active.shading.color_type='TEXTURE'
        area.spaces.active.region_3d.view_distance=10
        area.spaces.active.region_3d.view_location=(0,0,3)

for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        space=area.spaces.active
        space.overlay.show_overlays=False
        space.region_3d.view_rotation=Vector((.35,1,-.16)).to_track_quat('-Z','Y')
        space.region_3d.view_perspective='ORTHO'
# Vista de la lámina con brazos bajos. El rig conserva la base en T.
def rest(down):
    for side,sign in [('Left',1),('Right',-1)]:
        pivot=pos(142*sign,0,432)
        for limb in ['UpperArm','LowerArm','Hand']:
            for obj in groups[side+limb]:
                obj.matrix_world=Matrix.Translation(pivot)@Matrix.Rotation(sign*pi/2,4,'Y')@Matrix.Translation(-pivot) if down else Matrix.Identity(4)
rest(True)
view('Front',(0,-15,0),850)
view('Angle',(6,-18,4),850)
view('Back',(0,15,0),900)
view('Side',(15,0,0),800)
view('Left',(-15,0,0),540)
view('Iso',(42,-42,58),720)
bpy.context.view_layer.update()
scene.render.filepath='//Preview.png'
op.wm.save_as_mainfile(filepath=path('.blend'))
if '--draft' in sys.argv:
    print('@@JSON@@{"ok":true}')
    sys.exit(0)
op.wm.open_mainfile(filepath=path('.blend'))
scene=bpy.context.scene
cam=scene.camera
groups={k:[o for o in scene.objects if o.get('owner')==k] for k in joints}
rest(False)
bpy.context.view_layer.update()
for o in list(scene.objects):
    if o.hide_render:bpy.data.objects.remove(o,do_unlink=True)
# Ensamblado rígido, sin pesos compartidos entre piezas.
root='HumanoidRootPart'
anchors={k:pos(x,0,h) for k,(_,_,x,h) in joints.items()}
anchors[root]=anchors['LowerTorso']
parts={}
payload={}
for key,(parent,motor,x,h) in joints.items():
    op.object.select_all(action='DESELECT')
    for obj in groups[key]:obj.select_set(True)
    bpy.context.view_layer.objects.active=groups[key][0]
    if len(groups[key])>1:op.object.join()
    obj=bpy.context.object
    obj.name=key
    obj.data.name=key
    parts[key]=obj
    scene.cursor.location=anchors[key]
    op.object.origin_set(type='ORIGIN_CURSOR')
    data=obj.data
    data.calc_loop_triangles()
    uv=data.uv_layers.active.data
    points={}
    indices=[]
    for tri in data.loop_triangles:
        for j in tri.loops:
            p=obj.matrix_world@data.vertices[data.loops[j].vertex_index].co
            u,v=uv[j].uv
            point=(p.x,p.z,-p.y,u,1-v)
            indices.append(points.setdefault(point,len(points)))
    payload[key]=dict(vertices=list(points),indices=indices,parent=parent,motor=motor,pivot=[x*scale,(floor-h)*scale,0])
cache=base/'.preview'
cache.mkdir(exist_ok=True)
(cache/'geometry.json').write_text(json.dumps(payload))
scene.cursor.location=(0,0,0)
op.object.select_all(action='DESELECT')
op.object.armature_add(enter_editmode=True)
rig=bpy.context.object
rig.name=name+'Rig'
bones=rig.data.edit_bones
bones.remove(bones[0])
for key,a in anchors.items():
    b=bones.new(key)
    b.head=a
    b.tail=a+Vector((0,0,.26 if key==root else .52))
for key,(parent,*_) in joints.items():bones[key].parent=bones[parent]
op.object.mode_set(mode='OBJECT')
rig.show_in_front=False
rig.data.display_type='STICK'
for key,obj in parts.items():
    obj.parent=rig
    obj.vertex_groups.new(name=key).add(list(range(len(obj.data.vertices))),1,'REPLACE')
    obj.modifiers.new('Rigid','ARMATURE').object=rig
    obj.select_set(True)
op.export_scene.gltf(filepath=path('R15.glb'),use_selection=True,export_animations=False)
op.export_scene.fbx(filepath=path('R15.fbx'),use_selection=True,use_triangles=True,add_leaf_bones=False,bake_anim=False,path_mode='COPY',embed_textures=True)

sys.path.insert(0,str(Path(__file__).resolve().parents[2]))
import apply_motion_to_character as library
from mathutils import Quaternion
sample=library.build_sampler('shinobi_agile')
scene.render.fps=30
conv=Matrix(((-1,0,0),(0,0,1),(0,1,0)))
clips={}
for label,alias in zip(library.PRESETS['agile_male'][0],['AgileStride','NinjaSprint']):
    length=library.CLIP_MAP[label].frames
    rig.animation_data_clear()
    last={}
    frames=[]
    for f in range(length+1):
        scene.frame_set(f+1)
        rot,offset=sample(label,float(f))
        mapped={'LowerTorso':rot['Pelvis'],'UpperTorso':rot['Torso'],'Head':rot['Head']}
        lean=Quaternion().slerp(rot['Torso'],.58)
        mapped['LowerTorso']=rot['Pelvis']@lean
        mapped['UpperTorso']=lean.inverted()@rot['Torso']
        for side,suffix in [('Left','.L'),('Right','.R')]:
            for limb,src in zip(['UpperArm','LowerArm','Hand','UpperLeg','LowerLeg','Foot'],['UpperArm','Forearm','Hand','Thigh','Shin','Foot']):
                q=rot[src+suffix]
                mapped[side+limb]=lean.inverted()@q if limb=='UpperLeg' else q
        frame={}
        for k,q in mapped.items():
            b=rig.pose.bones[k]
            basis=b.bone.matrix_local.to_3x3()
            local=(basis.transposed()@q.to_matrix()@basis).to_quaternion()
            if k in last and last[k].dot(local)<0:local.negate()
            last[k]=local
            b.rotation_quaternion=local
            b.keyframe_insert('rotation_quaternion')
            m=conv@q.to_matrix()@conv.transposed()
            frame[joints[k][1]]=[0,0,0]+[round(v,6) for row in m for v in row]
        b=rig.pose.bones[root]
        b.location=(0,0,0)
        bpy.context.view_layer.update()
        lowest=min((rig.pose.bones[k].matrix@rig.data.bones[k].matrix_local.inverted()@o.matrix_world@v.co).z for k,o in parts.items() if k.endswith('Foot') for v in o.data.vertices)
        shift=offset*.6
        shift.z-=lowest
        b.location=b.bone.matrix_local.to_3x3().transposed()@shift
        b.keyframe_insert('location')
        frame['Root'][:3]=[round(v,6) for v in conv@shift]
        if f<length:frames.append(frame)
    clips[alias]=frames
    action=rig.animation_data.action
    action.name=label
    action.use_fake_user=True
    scene.frame_end=length
    scene.frame_set(1)
    view(label,(-12,-14,3),720,7.7)
    scene.cycles.samples=1
    for f in range(0,length,2):
        scene.frame_set(f+1)
        scene.render.filepath=str(cache/f'{label}{f:02}.png')
        scene.render.resolution_x=scene.render.resolution_y=300
        op.render.render(write_still=True)
(cache/'clips.json').write_text(json.dumps(clips))
scene.frame_set(1)
scene.render.resolution_x=scene.render.resolution_y=900
scene.render.filepath='//Preview.png'
rig.animation_data.action=None
for bone in rig.pose.bones:bone.matrix_basis=Matrix.Identity(4)
bpy.context.view_layer.update()
op.wm.save_as_mainfile(filepath=path('R15.blend'))
for ext in ['glb','fbx']:
    op.wm.read_factory_settings(use_empty=True)
    if ext=='glb':op.import_scene.gltf(filepath=path('R15.glb'))
    else:op.import_scene.fbx(filepath=path('R15.fbx'))
    print([(o.name,len(o.data.polygons)) for o in bpy.context.scene.objects if o.type=='MESH'])
    # El importador glTF genera una esfera auxiliar para dibujar huesos.
    imported=[o for o in bpy.context.scene.objects if o.type=='MESH' and o.find_armature()]
    print(ext,len(imported),[len(o.data.bones) for o in bpy.context.scene.objects if o.type=='ARMATURE'])
    assert {o.name for o in imported}==set(joints) and all(o.data.uv_layers for o in imported)




print('@@JSON@@'+json.dumps(dict(ok=True,parts=len(joints),clips=list(clips))))
