"""Blender en segundo plano, con la lámina de referencia como argumento tras --."""
import bpy, bmesh, sys, json, numpy as np
from pathlib import Path
from math import *
from mathutils import Vector, Matrix
op=bpy.ops
op.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
scene=bpy.context.scene
name='BC_AntiMagic_AlterForm'
base=Path(__file__).resolve().parents[1]/'art'/'Skins'/name
base.mkdir(exist_ok=True)
def path(ext): return str(base/(name+ext))
floor=834
scale=6/614
def pos(x,y,h): return Vector((x*scale,y*scale,(floor-h)*scale))
# Atlas de paneles proyectados y muestras de color para las caras oblicuas.
src=bpy.data.images.load(sys.argv[sys.argv.index('--')+1])
assert tuple(src.size)==(2720,1530)
src.colorspace_settings.name='Non-Color'
pixels=np.empty(2720*1530*4,np.float32)
src.pixels.foreach_get(pixels)
ref=pixels.reshape(1530,2720,4)[::-1]
atlas=np.ones((1024,1024,4),np.float32)
atlas[:800,:580]=ref[120:920,:580]
atlas[:800,580:1020]=ref[120:920,629:1069]
atlas[200:675,584:644]=ref[893:1368,2400:2520:2]
colors='374e66 233346 252328 393634 f0ccaa cd9c77 785139 4d3224 16151a d2cbbc e8e3d6 989081 bba16a 927946 373441 282631 29282a 1d1c20 444346 9fa7b0 dce3e9 e8e0ce c1b8a6 323233 232225 353438 574335 25232b'.split()
for i,col in enumerate(colors):
    x=i%14*70;y=810+i//14*72
    atlas[y:y+70,x:x+70,:3]=np.array(list(bytes.fromhex(col)))/255
img=bpy.data.images.new('EclipseAtlas',1024,1024,alpha=False)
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
                u+=p[0]*.04+p[1]*.011;v+=(p[2]-460)*.04+p[1]*.03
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

joints={'LowerTorso':('HumanoidRootPart','Root',0,622),'UpperTorso':('LowerTorso','Waist',0,552),'Head':('UpperTorso','Neck',0,414)}
def front(x,h):return 333+x,h
def back(x,h):return 800-x,h
def plate(label,outline,y,depth,c,paint=None,ridge=None):
    n=len(outline)
    vs=[(x,(y(x,h) if callable(y) else y)+d,h) for d in (0,depth) for x,h in outline]
    faces=[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
    faces.append(tuple(range(n,n*2)))
    if ridge:
        vs.append(ridge)
        faces.extend([(i,(i+1)%n,2*n) for i in range(n)])
    else:faces.append(tuple(range(n)))
    return mesh(label,vs,faces,lambda i,x,b,h:paint(x,h) if paint and i>n else c)
def line(label,points,y,w,c):
    for (x,h),(a,t) in zip(points,points[1:]):
        length=hypot(t-h,a-x)
        dx,dh=w*(t-h)/length,w*(x-a)/length
        plate(label,[(x-dx,h-dh),(a-dx,t-dh),(a+dx,t+dh),(x+dx,h+dh)],y,3,c)
part='LowerTorso'
block('Tunic',0,[(535,71,39,8),(560,82,46,7),(589,79,45,7),(630,86,48,7)],21,front,back,22)
box('Belt',0,573,598,83,50,6,3,front=front,back=back,edge=7)
box('Buckle',0,571,605,21,5,12,3,-52,front=front,edge=13)
box('Satchel',98,585,668,18,35,6,5,0,front=front,back=back,edge=7)
box('Flap',98,588,607,19,37,7,3,edge=6)
for pts in [[(84,609),(110,658)],[(110,609),(84,658)]]:line('Seam',pts,-37,1.6,7)
part='UpperTorso'
block('Vest',0,[(416,69,39,8),(446,90,49,10),(537,87,49,9),(564,78,44,8)],0,front,back,1)
for sign in [-1,1]:
    box('Yoke',sign*102,419,442,30,45,16,6,edge=23)
box('Neck',0,389,450,34,34,4,6,edge=5)
# Capa acampanada con ribete que sigue el bajo asimétrico.
for s in [-1,1]:
    for rear in [False,True]:
        contour=[(-45,445),(-65,404),(-91,417),(-140,422),(-128,475),(-101,509),(-74,523)] if s<0 else [(-43,446),(-14,439),(0,442),(42,416),(83,416),(139,422),(128,475),(86,517),(-15,534)]
        if rear:contour=[(s*x,h) for x,h in [(0,415),(56,405),(98,421),(139,423),(128,476),(82,515),(12,533),(0,502)]]
        def drape(x,h):return (1 if rear else -1)*(54+(h-420)*.098-max(abs(x)-85,0)*.22)
        plate('Mantle',contour,drape,-14 if rear else 14,16,back if rear else front)
        edge=contour[-5:] if rear or s<0 else contour[-4:]
        for (x,h),(a,t) in zip(edge,edge[1:]):
            plate('Braid',[(x,h),(a,t),(a*.964,t-4),(x*.964,h-4)],lambda u,v:drape(u,v)+(1 if rear else -1),-3 if rear else 3,12)
block('Collar',0,[(406,61,30,12,13),(420,70,42,12,9),(439,57,52,12,4),(447,48,53,12)],16,None,back,14)
plate('Hood',[(-71,406),(0,418),(71,406),(56,447),(30,471),(0,480),(-31,468),(-60,435)],69,-19,16,back,(0,79,450))
box('Pin',-43,440,459,10,5,12,4,-60,front=front,edge=13)
wing=[(-42,439),(-96,389),(-111,339),(-96,349),(-101,327),(-122,305),(-117,327),(-184,283),(-285,254),(-249,278),(-241,289),(-232,286),(-217,296),(-214,306),(-230,303),(-215,325),(-204,320),(-193,332),(-190,346),(-196,351),(-207,350),(-209,366),(-221,389),(-197,377),(-184,384),(-176,377),(-166,382),(-163,405),(-155,401),(-152,390),(-144,390),(-142,405),(-153,421),(-151,448),(-139,436),(-122,434),(-109,443),(-104,437),(-71,450)]
plate('RaggedWing',wing,lambda x,h:28-.51*x,10,17)
for path2 in [[(-73,437),(-101,392),(-118,333),(-185,284),(-280,255)],[(-118,333),(-183,353),(-216,384)]]:
    line('WingSpar',path2,lambda x,h:25-.51*x,2.4,23)
part='Head'
block('Face',0,[(422,34,32,9),(414,47,46,7),(375,54,49,6),(331,53,47,7),(306,34,34,8)],4,front,None,5)
for s in [-1,1]:
    box('Ear',s*53,359,391,9,11,4,4,edge=5)
block('HairBase',0,[(288,40,36,14),(323,63,58,13),(355,61,49,14,9),(401,48,26,12,27)],9,None,back,11)
# Mechones radiales de dos tonos con crestas desplazadas.
for i in range(14):
    a=i*tau/14
    s=sin(a)
    c=cos(a)
    def polar(r,j,h):return (r*s+j*c,-r*c+j*s,h)
    dark=s<-.05 and c>-.65
    rows=[[polar(r+u,j,h) for u,j in [(d,0),(0,w),(-d,0),(0,-w)]] for r,h,d,w in [(39,335,18,25),(51,309,20,24),(77 if i%2 else 59,272+17*cos(i*4),1,1)]]
    rings('Crown',rows,lambda k,*p:([16,17,8,23] if dark else [10,9,11,9])[k%4])
    if abs(s)>.7 or c<0:
        rings('Nape',[[polar(r+u,j,h) for u,j in [(d,0),(0,w),(-d,0),(0,-w)]] for r,h,d,w in [(48,336,14,21),(56,364,12,19),(76,351+i%3*20,1,1)]],17 if dark else 9)
block('Headband',0,[(305,53,53,10),(319,64,61,10),(338,65,61,10),(346,62,57,9)],14,lambda x,h:front(x,clamp(h+abs(x)*.17,314+abs(x)*.1,333+abs(x)*.16)),back,15)
for s in [-1,1]:
    plate('Temple',[(s*x,h) for x,h in [(42,337),(62,351),(81,345),(57,370)]],-51,23,9 if s>0 else 17,front,(s*60,-56,357))
plate('Horn',[(-49,341),(-57,311),(-75,294),(-91,310),(-84,327),(-65,330)],-57,65,17,front,(-72,-66,313))
plate('Forelock',[(-25,336),(2,330),(7,371),(-10,361)],-62,16,17,None,(-8,-70,349))
plate('SilverLock',[(0,337),(20,325),(39,341),(7,366)],-58,17,9,None,(15,-63,344))
for s in [-1,1]:
    plate('Fringe',[(s*x,h) for x,h in [(0,276),(18,281),(30,298),(17,291),(12,313),(9,299),(1,322)]],-66,28,9 if s>0 else 16,None,(s*8,-82,288))
plate('Cowlick',[(-4,290),(-5,251),(7,236),(25,221),(7,248),(2,284)],-35,12,17,front)

for s,side in [(1,'Left'),(-1,'Right')]:
    for limb,parent,motor,x,h in [('UpperArm','UpperTorso','Shoulder',94,466),('LowerArm',side+'UpperArm','Elbow',154,466),('Hand',side+'LowerArm','Wrist',185,466),('UpperLeg','LowerTorso','Hip',45,623),('LowerLeg',side+'UpperLeg','Knee',45,711),('Foot',side+'LowerLeg','Ankle',45,786)]:
        joints[side+limb]=(parent,side+motor,s*x,h)
    part=side+'UpperArm'
    box('Sleeve',s*122,426,507,40,40,0 if s>0 else 16,6,edge=1 if s>0 else 17)
    part=side+'LowerArm'
    box('Bracer',s*165,427,506,25,39,0 if s>0 else 16,5,edge=1 if s>0 else 17)
    box('Cuff',s*171,423,510,14,44,20,4,edge=19)
    if s<0:plate('Spur',[(-140,441),(-181,466),(-140,496),(-151,467)],-46,9,17,front,(-157,-54,468))
    part=side+'Hand'
    box('Gauntlet',s*209,426,507,29,39,4 if s>0 else 16,6,front=front,back=lambda x,h:front(x,h),edge=5 if s>0 else 17)
    x=45*s
    part=side+'UpperLeg'
    box('Trouser',x,606,728,41,43,0,8,front=front,back=back)
    part=side+'LowerLeg'
    box('Knee',x,702,752,41.5,43.5,0,7,front=front,back=back)
    box('Calf',x,742,798,35,34,4,5,front=front,back=back,edge=5)
    box('BootRim',x,773,796,41,43,16,4,front=front,back=back,edge=17)
    part=side+'Foot'
    block('Boot',x,[(779,36,36,6),(797,39,43,6),(810,40,55,8,-11),(829,40,56,7,-12)],23,front,back,16)
    box('Sole',x,824,834,40,56,17,3,-12,edge=8)
    box('Toe',x,802,825,35,16,19,6,-56,front=front,edge=18)
part='Sword'
outline=[(0,895),(30,949),(43,1219),(9,1214),(10,1235),(55,1235),(65,1243),(54,1252),(10,1250),(7,1338),(13,1356),(6,1365)]
plate('Greatsword',outline+[(-x,h) for x,h in reversed(outline[1:])],-6,12,17,lambda x,h:(584+(62+x)*.48,h-573))
for p in [[(32,1004),(52,1034),(35,1059),(43,1078),(36,1095)],[(34,1143),(55,1121),(94,1137),(99,1150),(119,1160)],[(-34,1202),(-65,1179),(-66,1151),(-56,1150),(-45,1165),(-33,1157)]]:
    line('Tendril',p,-4,4,17)
op.object.select_all(action='DESELECT')
for o in groups.pop('Sword'):
    o.location.z=5.2
    o.select_set(True)
op.export_scene.gltf(filepath=path('Sword.glb'),use_selection=True)
for o in bpy.context.selected_objects:
    o.location.x=3
    o.hide_render=True
    o.hide_set(True)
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

view('Front',(0,-15,0),960)
view('Angle',(-10,-15,4),900)
view('Back',(0,15,0),900)
view('Side',(15,0,0),800)
view('Iso',(42,-42,58),800)
scene.render.filepath='//Preview.png'
op.wm.save_as_mainfile(filepath=path('.blend'))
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

sys.path.insert(0,str(Path(__file__).resolve().parent))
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
    scene.cycles.samples=2
    for f in range(0,length,2):
        scene.frame_set(f+1)
        scene.render.filepath=str(cache/f'{label}{f:02}.png')
        scene.render.resolution_x=scene.render.resolution_y=360
        op.render.render(write_still=True)
(cache/'clips.json').write_text(json.dumps(clips))
scene.frame_set(1)
scene.render.resolution_x=scene.render.resolution_y=900
scene.render.filepath='//Preview.png'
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



