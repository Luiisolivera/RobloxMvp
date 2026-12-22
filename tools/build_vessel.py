"""Blender en segundo plano, con la lámina de referencia como argumento tras --."""
import bpy, bmesh, sys, json, numpy as np
from pathlib import Path
from math import *
from mathutils import Vector, Matrix
op=bpy.ops
op.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
scene=bpy.context.scene
fox='--fox' in sys.argv
cloak='--cloak' in sys.argv
name='NAR_FoxyNinja' if fox else 'JJK_VesselCloak' if cloak else 'JJK_Vessel'
base=Path(__file__).resolve().parents[1]/'art'/('Skins' if cloak else 'Characters')/('NAR_FoxNinja' if fox else name)
base.mkdir(exist_ok=True)
def path(ext): return str(base/(name+ext))
floor=898 if fox else 904 if cloak else 886
scale=6/(818 if fox else 852 if cloak else 727)
def pos(x,y,h): return Vector((x*scale,y*scale,(floor-h)*scale))
# Atlas de paneles proyectados y muestras de color para las caras oblicuas.
src=bpy.data.images.load(sys.argv[sys.argv.index('--')+1])
assert tuple(src.size)==(2720,1530)
src.colorspace_settings.name='Non-Color'
pixels=np.empty(2720*1530*4,np.float32)
src.pixels.foreach_get(pixels)
ref=pixels.reshape(1530,2720,4)[::-1]
atlas=np.ones((1024,1024,4),np.float32)
atlas[:800,:960]=ref[120:920,:960]
colors='34394e 272a3d 191b2a 495269 f3ceaa d8a581 392727 513a32 251b20 de9289 eba599 c27672 a35f60 ffc1ae b43b3d 83252b d4524b 591e27 242122 c7984e 292932'.split()
if fox:
    atlas[:800,710:1000]=ref[120:920,934:1224]
    atlas[:100,:100]=ref[350:450,1520:1620]
    colors='434249 34333b 212129 54535b ecc6a9 cf9e81 332d2c 514744 231e20 eed15c fde88b d9b342 b89135 fff2a5 ec873e b85824 f99c50 99481d 554c3d 886550 dcdad1 aeb1b6 3a3c49 272a34 877668 675c4d 474851 753929'.split()
elif cloak:
    atlas[:800,650:950]=ref[120:920,840:1140]
    colors='30465f 24384d 1e1d26 403e47 e3c3a5 c69576 302d33 493728 191822 c2b99d e1d9bd a79d82 82775f e7ddb9 2c2a35 1d1b25 bfa462 937642 292832 795238 d9d6cf 8a919b 3e4148 15151b'.split()
for i,col in enumerate(colors):
    x=i%14*70;y=810+i//14*72
    atlas[y:y+70,x:x+70,:3]=np.array(list(bytes.fromhex(col)))/255
img=bpy.data.images.new('FoxAtlas' if fox else 'VesselAtlas',1024,1024,alpha=False)
img.pixels.foreach_set(atlas[::-1].copy().ravel())
img.filepath_raw=path('Atlas.png')
img.file_format='PNG'
img.save()
img.pack()
mat=bpy.data.materials.new('UniformInk')
mat.use_nodes=True
nodes=mat.node_tree.nodes
tex=nodes.new('ShaderNodeTexImage')
tex.image=img
tex.location=(-420,260)
shader=nodes.get('Principled BSDF')
mat.node_tree.links.new(tex.outputs[0],shader.inputs['Base Color'])
shader.inputs['Roughness'].default_value=.93
shader.inputs['Specular IOR Level'].default_value=.08
groups={}
def mesh(label,vs,faces,paint):
    data=bpy.data.meshes.new(label)
    data.from_pydata([pos(*p) for p in vs],[],faces)
    data.materials.append(mat)
    uv=data.uv_layers.new()
    for f in data.polygons:
        for j in f.loop_indices:
            p=vs[data.loops[j].vertex_index]
            c=paint(f.index,*p) if callable(paint) else paint
            if isinstance(c,int):
                u,v=c%14*70+35,810+c//14*72+35
                u+=p[0]*.04;v+=(p[2]-460)*.04+p[1]*.03
            else: u,v=c[0],c[1]-120
            uv.data[j].uv=(u/1024,1-v/1024)
    bm=bmesh.new()
    bm.from_mesh(data)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    assert all(e.is_manifold for e in bm.edges),label
    bm.to_mesh(data)
    bm.free()
    obj=bpy.data.objects.new(label,data)
    scene.collection.objects.link(obj)
    groups.setdefault(part,[]).append(obj)
    return obj

def rings(label,rows,paint):
    n=len(rows[0])
    faces=[]
    for j in range(len(rows)-1):
        for i in range(n):
            a=j*n+i;b=j*n+(i+1)%n
            faces.append((a,b,b+n,a+n))
    faces.extend([tuple(range(n)),tuple(range(len(rows)*n-n,len(rows)*n))])
    return mesh(label,sum(rows,[]),faces,paint)

def block(label,x,levels,color,front=None,back=None,edge=1):
    rows=[]
    for h,w,d,r,*offset in levels:
        y=offset[0] if offset else 0
        rows.append([(x+a,y+b,h) for a,b in [(-w+r,-d),(w-r,-d),(w,-d+r),(w,d-r),(w-r,d),(-w+r,d),(-w,d-r),(-w,-d+r)]])
    def panel(i,a,b,h):
        if i>=8*(len(rows)-1):return color
        k=i%8
        if label=='Face' and i//8 not in (1,2):return 4
        if k==0 and front:return front(a,h)
        if k==4 and back:return back(a,h)
        return edge if k%2 else color
    return rings(label,rows,panel)

def box(label,x,h,t,w,d,c,r=6,y=0,**kw):
    return block(label,x,[(h,w-r*.6,d-r*.6,r,y),(h+r,w,d,r,y),(t-r,w,d,r,y),(t,w-r*.6,d-r*.6,r,y)],c,**kw)
def clamp(a,l,h):return max(l,min(a,h))


# Las piezas solapan sus tapas en los ejes de giro.
def radial(a,r,h):return (r*sin(a),-r*cos(a),h)
def tuft(a,r,h,tipR,tipH,w,twist):
    center=Vector(radial(a,r,h))
    tip=Vector(radial(a+twist,tipR,tipH))
    tangent=Vector((cos(a),sin(a),0))
    normal=tangent.cross(tip-center).normalized()
    vs=[tuple(center+tangent*(w*cos(t))+normal*(w*.84*sin(t))) for t in [0,pi/2,pi,3*pi/2]]+[tuple(tip)]
    mesh('Lock',vs,[(0,1,4),(1,2,4),(2,3,4),(3,0,4),(0,1,2,3)],lambda i,*_: [9,10,11,12,11][i])
if fox:
    exec(Path(__file__).with_name('fox_ninja.py').read_text(encoding='utf-8-sig'))
elif cloak:
    exec(Path(__file__).with_name('vessel_cloak.py').read_text(encoding='utf8'))
else:
    part='UpperTorso'
    def jacket(x,h):
        u=285+x
        return (u,max(h,427-abs(x)*.17))
    def lining(x,h):return (804-x,max(h,436-abs(x)*.21))
    block('Jacket',0,[(383,109,51,7),(392,117,59,8),(469,116,59,7),(541,109,55,8),(555,104,49,9)],0,jacket,lining)
    part='LowerTorso'
    block('Hem',0,[(532,100,49,8),(544,110,56,8),(614,119,60,8),(626,111,53,7)],0,jacket,lining)
    joints={'LowerTorso':('HumanoidRootPart','Root',0,615),'UpperTorso':('LowerTorso','Waist',0,544),'Head':('UpperTorso','Neck',0,377)}
    for s,side in [(1,'Left'),(-1,'Right')]:
        x=s*175
        def sleeve(a,h):return (285+a,clamp(h,393,578))
        def pants(a,h):return (285+a,clamp(h,636,785))
        for limb,parent,joint,h in [('UpperArm','UpperTorso','Shoulder',427),('LowerArm',side+'UpperArm','Elbow',497),('Hand',side+'LowerArm','Wrist',594),('UpperLeg','LowerTorso','Hip',635),('LowerLeg',side+'UpperLeg','Knee',721),('Foot',side+'LowerLeg','Ankle',813)]:
            joints[side+limb]=(parent,side+joint,x if joint in ('Shoulder','Elbow','Wrist') else s*60,h)
        part=side+'UpperArm'
        box('Sleeve',x,384,508,58,59,0,8,front=sleeve,back=sleeve)
        box('ShoulderCap',s*132,408,474,28,46,1,13)
        part=side+'LowerArm'
        block('Forearm',x,[(481,48,47,8),(500,55,58,7),(578,59,60,6),(587,56,56,5)],0,sleeve,sleeve)
        box('Cuff',x,581,601,56,57,14,3,edge=15)
        part=side+'Hand'
        box('Fist',x,587,628,54,54,4,7,edge=5)
        part=side+'UpperLeg'
        x=s*60
        box('Trouser',x,617,733,59,58,0,9,front=pants,back=pants)
        part=side+'LowerLeg'
        block('Shin',x,[(701,48,47,7),(726,58,59,8),(784,60,64,8),(795,54,57,8)],0,pants,pants)
        box('Sock',x,776,839,50,51,18,5,edge=2)
        part=side+'Foot'
        box('Sole',x,866,886,57,82,18,5,-19,edge=2)
        block('HighTop',x,[(814,51,55,7,3),(821,55,58,7,3),(842,53,62,8,0),(855,56,78,10,-18),(872,56,82,9,-19)],14,edge=15)
        box('Tongue',x,804,857,34,16,16,5,-53,edge=15)
        for j in range(3):
            for sign in [-1,1]:
                lace=box('Lace',x,827+j*10,831+j*10,32,5,18,1,-70-max(0,j-1)*7,edge=6)
                for v in lace.data.vertices:
                    v.co.z+=sign*.15*(v.co.x-x*scale)
                    v.co.y+=.4*sign*.15*(v.co.x-x*scale)
        # Cierre redondeado interior para flexión.
        for limb,h,w,d,c in [('LowerLeg',721,54,54,0),('LowerArm',497,51,54,0),('Foot',813,47,45,18),('Hand',594,48,33,14)]:
            part=side+limb
            a=joints[part][2]
            rings('Joint', [[(a+u,d*cos(t*pi/10),h+d*sin(t*pi/10)) for t in range(20)] for u in (-w,w)],c)
    part='Head'
    block('Face',0,[(230,54,51,10),(269,69,68,16),(322,69,68,16),(351,67,66,16),(367,59,60,14),(376,45,43,9)],4,lambda x,h:(285+x,clamp(h,271,351)) if 269<=h<=351 else 4,edge=4)
    box('Neck',0,340,404,45,44,5,6,edge=5)
    # Nuca, patillas y mechones esculpidos.
    def hairline(a,r,h):
        return radial(a,r*.93/(cos(a)**6+sin(a)**6)**(1/6),h)
    rings('Undercut',[[hairline(a,r,h(a)) for a in np.linspace(0,tau,48,endpoint=False)] for r,h in [
        (59,lambda a:205),(79,lambda a:246-14*cos(a)),(78,lambda a:289-46*cos(a)-16*sin(a)**2),(69,lambda a:293-46*cos(a)-16*sin(a)**2)]],lambda i,*_:7 if i%4 else 6)
    for s in (-1,1):
        block('Sideburn',s*65,[(253,12,34,5,-15),(279,10,23,4,-18),(307,6,5,2,-29)],6,edge=6)
    rings('Crown',[[radial(a,r,h) for a in np.linspace(0,tau,24,endpoint=False)] for r,h in [(18,176),(58,189),(83,219),(84,245),(66,254)]],lambda i,*_:9 if i<48 else 11)
    for j in range(23):
        a=tau*j/23
        tuft(a,70,227,88+4*cos(j*4),274-14*cos(a)+7*sin(5*a)+4*cos(j*7),17,-.11)
    for j in range(16):
        a=tau*(j+.4)/16
        tuft(a,64,216,101+4*cos(3*a),237+10*cos(5*a),23,.055)
    for j in range(13):
        a=tau*j/13
        tuft(a,51,207,83+7*cos(3*a),193+12*sin(4*a),25,-.04)
    for j in range(8):
        a=tau*(j+.2)/8
        tuft(a,28,201,48+8*sin(3*a),168+7*cos(3*a),22,.1)
    tuft(.5,1,193,10,159,22,0)
    part='UpperTorso'
    # Cuello de tela con borde interior y caída en punta.
    rows=[]
    for r,h,dip in [(57,363,17),(87,336,27),(98,343,30),(92,359,29),(105,375,30),(104,387,34),(87,397,28),(52,390,15)]:
        rows.append([radial(a,r,h+dip*abs(cos(a))**3+3*sin(2*a)) for a in np.linspace(0,tau,40,endpoint=False)])
    def fabric(i,x,y,h):
        if i<40 or i>=240:return 17
        if abs(cos((i%40+.5)*tau/40))>.50:
            u=clamp(x,-76,76)
            return (285+u if y<0 else 804-u,clamp(h,353+22*(1-abs(u)/76),376+40*(1-abs(u)/76)))
        return [17,16,14,15,14,15][i//40]
    rings('Cowl',rows,fabric)
    
    
# Cámara y luz de revisión.
scene.render.engine='CYCLES'
scene.cycles.samples=3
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
def view(label,offset,size=600,width=7):
    cam.location=Vector(offset)+Vector((0,0,3))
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
view('Front',(0,-15,0))
view('Angle',(10,-15,4))
view('Back',(0,15,0))
if fox: view('Side',(15,0,0))
view('Iso',(42,-42,58),600,6.6)
if fox:
    # La vista en T conserva el largo de las mangas de la lámina.
    for side,sign in [('Left',1),('Right',-1)]:
        for limb in ['UpperArm','LowerArm','Hand']:
            for obj in groups[side+limb]:
                obj.hide_render=obj.name.startswith('Shoulder')
                obj.matrix_world=Matrix.Translation(pos(187*sign,0,401)) @ Matrix.Rotation(-sign*pi/2,4,'Y') @ Matrix.Translation(-pos(187*sign,0,401))
    view('ReferencePose',(0,-15,0))
    for pieces in groups.values():
        for obj in pieces:
            obj.matrix_world=Matrix.Identity(4)
            obj.hide_render=False
    bpy.context.view_layer.update()
op.wm.save_as_mainfile(filepath=path('.blend'))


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
rig.name='FoxRig' if fox else 'VesselRig'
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
op.export_scene.fbx(filepath=path('R15.fbx'),use_selection=True,add_leaf_bones=False,bake_anim=False,path_mode='COPY',embed_textures=True)
scene.render.fps=24
def rotate(key,angle,tilt=0,yaw=0):
    b=rig.pose.bones[key]
    basis=b.bone.matrix_local.to_3x3()
    m=Matrix.Rotation(radians(yaw),3,'Z')@Matrix.Rotation(radians(tilt),3,'Y')@Matrix.Rotation(radians(angle),3,'X')
    b.rotation_quaternion=(basis.transposed()@m@basis).to_quaternion()
    b.keyframe_insert('rotation_quaternion')
def cycle(run,length,label):
    rig.animation_data_clear()
    for f in range(length+1):
        scene.frame_set(f+1)
        t=tau*f/length
        lean=(32 if fox else 28) if run else 6
        rotate('UpperTorso',lean+2*cos(2*t),0,(-8 if run else -6)*cos(t))
        rotate('Head',-lean*.74,0,5*cos(t))
        for s,side in [(1,'Left'),(-1,'Right')]:
            step=s*cos(t)
            lift=max(0,-s*sin(t))
            knee=(15+55*lift if run else 6+26*lift)
            thigh=(43 if run else 26)*step-(16 if run else 5)
            rotate(side+'UpperLeg',thigh)
            rotate(side+'LowerLeg',knee)
            rotate(side+'Foot',clamp(-thigh-knee+lift*(42 if run else 21),-24,29))
            rotate(side+'UpperArm',(26 if fox else 23)+10*step if run else 7+24*step,-s*(13 if run else 6))
            rotate(side+'LowerArm',-12 if run else -17+7*step)
        bpy.context.view_layer.update()
        lowest=min((rig.pose.bones[k].matrix@rig.data.bones[k].matrix_local.inverted()@o.matrix_world@v.co).z for k,o in parts.items() if k.endswith('Foot') for v in o.data.vertices)
        b=rig.pose.bones[root]
        b.location.y+=-lowest+(.11*sin(t)**4 if run else 0)
        b.keyframe_insert('location')
    action=rig.animation_data.action
    action.name=label
    action.use_fake_user=True
    scene.frame_end=length
    scene.frame_set(1)
    view(label,(13,-12,4),540,7.7)
    scene.cycles.samples=2
    for f in range(length):
        scene.frame_set(f+1)
        scene.render.filepath=str(cache/f'{label}{f:02}.png')
        scene.render.resolution_x=scene.render.resolution_y=320
        op.render.render(write_still=True)
cycle(True,16,'NinjaSprint')
cycle(False,24,'AgileStride')
scene.frame_set(0)
for b in rig.pose.bones:
    b.matrix_basis=Matrix.Identity(4)
    b.keyframe_insert('rotation_quaternion')
    b.keyframe_insert('location')
op.wm.save_as_mainfile(filepath=path('R15.blend'))
clips={}
conv=Matrix(((-1,0,0),(0,0,1),(0,1,0)))
for action in list(bpy.data.actions):
    print(action.name,action.frame_range)
    rig.animation_data.action=action
    frames=[]
    for f in range(1,int(action.frame_range.y)):
        scene.frame_set(f)
        frame={}
        for b in rig.pose.bones:
            basis=b.bone.matrix_local.to_3x3()
            m=conv@basis@b.matrix_basis.to_3x3()@basis.transposed()@conv.transposed()
            t=conv@basis@b.location
            frame[b.name]=[round(v,6) for v in list(t)+sum((list(r) for r in m),[])]
        frames.append(frame)
    clips[action.name]=frames
(base/'.preview/clips.json').write_text(json.dumps(clips))

for ext in ['glb','fbx']:
    op.wm.read_factory_settings(use_empty=True)
    if ext=='glb':op.import_scene.gltf(filepath=path('R15.glb'))
    else:op.import_scene.fbx(filepath=path('R15.fbx'))
    print([(o.name,len(o.data.polygons)) for o in bpy.context.scene.objects if o.type=='MESH'])
    # El importador glTF genera una esfera auxiliar para dibujar huesos.
    imported=[o for o in bpy.context.scene.objects if o.type=='MESH' and o.find_armature()]
    print(ext,len(imported),[len(o.data.bones) for o in bpy.context.scene.objects if o.type=='ARMATURE'])
    assert {o.name for o in imported}==set(joints) and all(o.data.uv_layers for o in imported)

