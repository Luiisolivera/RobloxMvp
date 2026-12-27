"""Blender en segundo plano, con la lámina de referencia como argumento tras --."""
import bpy, bmesh, sys, json, numpy as np
from pathlib import Path
from math import *
from mathutils import Vector, Matrix
assert bpy.app.background
op=bpy.ops
source=Path(__file__).resolve().parents[3]/'art/Characters/BC_WindSpirit/BC_WindSpirit.blend'
op.wm.open_mainfile(filepath=str(source))
for o in list(bpy.context.scene.objects):
    if o.type!='MESH' or o.name.startswith(('Shoulder','Case','Binding','Flyleaf','Paper','Spine')):
        bpy.data.objects.remove(o,do_unlink=True)
bpy.context.preferences.filepaths.save_version=0
scene=bpy.context.scene
name='Bc_WindSpirit_AlternateForm'
base=Path(__file__).resolve().parents[3]/'art'/'Skins'/name
def path(ext):
    return str(base/('R15' if ext.startswith('R15') else 'Previews' if ext.endswith('.png') and ext!='Atlas.png' else '')/(name+ext))
floor=766
scale=6/572
def pos(x,y,h): return Vector((x*scale,y*scale,(floor-h)*scale))
# Atlas de paneles proyectados y muestras de color para las caras oblicuas.
src=bpy.data.images.load(str(base/'Reference.png'))
assert tuple(src.size)==(2720,1530)
src.colorspace_settings.name='Non-Color'
pixels=np.empty(2720*1530*4,np.float32)
src.pixels.foreach_get(pixels)
ref=pixels.reshape(1530,2720,4)[::-1]
atlas=np.ones((1024,1024,4),np.float32)


old=bpy.data.images['WindAtlas']
old.pixels.foreach_get(atlas.ravel())
atlas=atlas[::-1].copy()
# Conservar las UV de la base y sustituir las zonas del rostro y el libro.
for y in range(280):
    atlas[y,425:705]=ref[round(1210+(y-138)*.59),np.rint(193+(np.arange(280)-141)*.60).astype(int)]
atlas[440:620,:260]=ref[1120:1300,2375:2635]
for i,col in enumerate(['b4efa9','8ac88c','ddffd2','599369'],24):
    x=i%14*70;y=810+i//14*72
    atlas[y:y+70,x:x+70,:3]=np.array(list(bytes.fromhex(col)))/255
img=bpy.data.images.new('SpiritAtlas',1024,1024,alpha=False)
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
                u+=22*cos(tau*(j-f.loop_start)/f.loop_total);v+=22*sin(tau*(j-f.loop_start)/f.loop_total)
            else: u,v=c[0],c[1]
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
        
        if k==0 and front:return front(a,h)
        if k==4 and back:return back(a,h)
        return edge if k%2 else color
    return rings(label,rows,panel)

def box(label,x,h,t,w,d,c,r=6,y=0,**kw):
    return block(label,x,[(h,w-r*.6,d-r*.6,r,y),(h+r,w,d,r,y),(t-r,w,d,r,y),(t,w-r*.6,d-r*.6,r,y)],c,**kw)
def clamp(a,l,h):return max(l,min(a,h))


# Las piezas solapan sus tapas en los ejes de giro.
def radial(a,r,h):return (r*sin(a),-r*cos(a),h)

joints={'LowerTorso':('HumanoidRootPart','Root',0,573),'UpperTorso':('LowerTorso','Waist',0,520),'Head':('UpperTorso','Neck',0,384)}
for side,s in [('Left',1),('Right',-1)]:
    for limb,parent,motor,x,h in [('UpperArm','UpperTorso','Shoulder',97,432),('LowerArm',side+'UpperArm','Elbow',173,432),('Hand',side+'LowerArm','Wrist',226,432),('UpperLeg','LowerTorso','Hip',46,581),('LowerLeg',side+'UpperLeg','Knee',46,674),('Foot',side+'LowerLeg','Ankle',46,737)]:
        joints[side+limb]=(parent,side+motor,s*(x+45 if h==432 else x),h)
for o in scene.objects:
    if o.type!='MESH':continue
    groups.setdefault(o['owner'],[]).append(o)
    o.data.materials[0]=mat
    if o['owner'].endswith(('Arm','Hand')):
        sign=1 if o['owner'].startswith('Left') else -1
        o.data.transform(Matrix.Translation((45*scale*sign,0,0)))
        if o.name.startswith('Sleeve'):
            for v in o.data.vertices:
                if v.co.x*sign<145*scale:v.co.x-=sign*34*scale
    if o.name.startswith('Band') and abs(sum(v.co.x for v in o.data.vertices)/len(o.data.vertices)/scale)<240:
        for loop in o.data.uv_layers.active.data:loop.uv.x+=9*70/1024;loop.uv.y+=72/1024

# Hombreras construidas en la postura de reposo y llevadas al eje del rig.
for side,sign in [('Left',1),('Right',-1)]:
    part=side+'UpperArm'
    pivot=pos(sign*142,0,432)
    for label,h,end,w,d,c in [('Epaulet',379,463,51,52,12),('Hem',455,458,51.5,52.6,13)]:
        piece=box(label,sign*142,h,end,w,d,c,5 if c==12 else 1,edge=c)
        piece.data.transform(Matrix.Translation(pivot)@Matrix.Rotation(-sign*pi/2,4,'Y')@Matrix.Translation(-pivot))
# Varillas biseladas y remates de cristal.
def shaft(label,a,b,r=3,c=24,tip=False):
    a,b=Vector(a),Vector(b)
    d=(b-a).normalized()
    u=d.orthogonal().normalized()
    v=d.cross(u)
    profile=[(0,r),(.75,r),(.80,r*2.35),(1,.15)] if tip else [(0,r),(1,r)]
    rings(label,[[tuple(a.lerp(b,t)+w*(u*cos(i*pi/4)+v*sin(i*pi/4))) for i in range(8)] for t,w in profile],
          lambda i,*_:26 if i%8 in (0,1) else 25 if i%8 in (4,5) else c)
part='Head'
for h in [238,254]:
    line=[(93*sin(t),-87*cos(t),h) for t in np.linspace(-.10,pi+.10,25)]
    for a,b in zip(line,line[1:]):shaft('Diadem',a,b,3.25)
for t in np.linspace(.1,pi-.1,8):
    x,y=93*sin(t),-87*cos(t)
    shaft('CrownSpire',(x,y,263),(x*1.04,y*1.04,161),3.55,24,True)
    shaft('Pendant',(x,y,252),(x,y,279),3.4,24,True)

part='UpperTorso'
# Ala única con nervadura, cantos de jade y dos cruces.
def depth(x):return 74+.16*x
outline=[(48,424),(87,363),(123,279),(163,230),(267,166),(224,292),(181,343),(104,387),(81,414),(113,430),(107,442),(67,432)]
verts=[(x,depth(x)+d,h) for d in [-7,7] for x,h in outline]
n=len(outline)
faces=[tuple(range(n)),tuple(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
mesh('SylphWing',verts,faces,lambda i,*_:24 if i<2 else 25)
for i,(x,h) in enumerate(outline):
    X,H=outline[(i+1)%n]
    shaft('WingRim',(x,depth(x)-7,h),(X,depth(X)-7,H),1.6,26)
for x,h,r in [(124,246,27),(223,337,37)]:
    for sx in [-1,1]:
        for sy in [-1,1]:
            X=x+sx*r
            shaft('CrossRay',(x,depth(x),h),(X,depth(X),h+sy*r),3.4,24,True)
def sun(t,r):
    x=128+r*cos(t)
    return (x,depth(x),426+r*sin(t))
for i in range(32):
    t=tau*i/32
    shaft('SunRing',sun(t,35),sun(t+tau/32,35),3.3)
    if i%4==0:
        shaft('SunPoint',sun(t,24),sun(t,56),3.4,24,True)

part='LowerTorso'
# El canto asoma por delante de la cadera izquierda.
for x,c in [(96,18),(107,20),(118,18)]:
    obj=box('GrimoirePages' if c==20 else 'GrimoireCover',x,537,632,10 if c==20 else 2.7,64,c,1.2,-9,edge=c)
    if c==18:
        for f in obj.data.polygons:
            if abs(f.normal.x)<.99:continue
            for j in f.loop_indices:
                v=obj.data.vertices[obj.data.loops[j].vertex_index].co/scale
                obj.data.uv_layers.active.data[j].uv=((184+(v.y+9)*.67)/1024,1-(476+(floor-v.z-537)*1.02)/1024)
box('GrimoireSpine',107,532,540,14,64,18,2,-9,edge=19)
box('Suspension',98,533,546,9,13,14,2,-25,edge=13)
for owner,items in groups.items():
    for obj in items:obj['owner']=owner
exec(Path(__file__).with_name('pipeline.py').read_text(encoding='utf8'))
