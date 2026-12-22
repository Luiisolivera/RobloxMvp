"""Construir en Blender 5.3 en segundo plano con --factory-startup."""
import bpy,bmesh,random,sys,json
from math import sin,cos,pi,radians,sqrt
from mathutils import Vector,Matrix,Euler
from pathlib import Path
from collections import defaultdict
from itertools import product
D=Path(__file__).resolve().parents[1]/'art/Bosses/Zenon'
T=Path(__file__).resolve().parents[1]/'tools'
assert bpy.app.background
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
scene.unit_settings.system='NONE'
bpy.context.preferences.filepaths.save_version=0
random.seed(81)
def group(name):
    c=bpy.data.collections.new(name)
    scene.collection.children.link(c)
    return c
body,extras,controls,studio=map(group,['01 R6','02 Wardrobe','03 Skeleton','04 Studio'])
def world(p):
    x,y,d=p
    return Vector((x/100,d/100,(602-y)/100))
root='HumanoidRootPart'
tor='Torso'
head='Head'
pivot={root:(0,302,0),tor:(0,302,0),head:(0,164,0)}
for s,L in [(-1,'Right'),(1,'Left')]:
    pivot[L+' Arm']=(s*98,219,0)
    pivot[L+' Leg']=(s*47,367,0)
arm=bpy.data.armatures.new('Zenon R6')
rig=bpy.data.objects.new('Zenon_R6',arm)
controls.objects.link(rig)
bpy.context.view_layer.objects.active=rig
rig.select_set(True)
rig.show_in_front=True
arm.display_type='STICK'
bpy.ops.object.mode_set(mode='EDIT')
for key,p in pivot.items():
    b=arm.edit_bones.new(key)
    b.head=world(p)
    b.tail=b.head+Vector((0,0,.46) if key!=root else (0,.66,0))
    if key!=root:b.parent=arm.edit_bones[root if key==tor else tor]
    b.use_deform=key!=root
    b.use_connect=False
bpy.ops.object.mode_set(mode='OBJECT')
for b in rig.pose.bones:
    b.rotation_mode='XYZ'
    b.lock_scale=(True,)*3
    b.lock_location=(b.name!=root,)*3
mat=bpy.data.materials.new('Zenon • Ink')
mat.use_nodes=True
nodes=mat.node_tree.nodes
bs=next(n for n in nodes if n.type=='BSDF_PRINCIPLED')
bs.inputs['Specular IOR Level'].default_value=0.0
bs.inputs['Roughness'].default_value=.94
tex=nodes.new('ShaderNodeTexImage')
tex.location=(-540,340)
tex.image=bpy.data.images.load(str(D/'Zenon_Color.png'))
mat.node_tree.links.new(tex.outputs[0],bs.inputs['Base Color'])
V,F,UV=[],[],[]
parts={}
def pts(seq):
    r=list(range(len(V),len(V)+len(seq)))
    V.extend([world(p) for p in seq])
    return r
def face(ids,c):
    F.append(list(ids))
    if isinstance(c,int):
        u,v=609+c%10*43,821+c//10*55
        c=[(u+9*cos(2*pi*j/len(ids)),v+9*sin(2*pi*j/len(ids))) for j in range(len(ids))]
    assert len(c)==len(ids)
    UV.extend([(x/1024,1-y/1024) for x,y in c])
def finish(name,bone):
    assert name not in parts
    center=world(pivot[bone])
    m=bpy.data.meshes.new(name)
    m.from_pydata([p-center for p in V],[],F)
    assert not m.validate(),name
    uv=m.uv_layers.new(name='Atlas')
    for loop,coord in zip(uv.data,UV):loop.uv=coord
    bm=bmesh.new()
    bm.from_mesh(m)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    assert all(e.is_manifold for e in bm.edges),name
    bm.to_mesh(m)
    bm.free()
    m.update()
    o=bpy.data.objects.new(name,m)
    (body if name==bone else extras).objects.link(o)
    m.materials.append(mat)
    o.location=center
    o.parent=rig
    o.vertex_groups.new(name=bone).add(list(range(len(m.vertices))),1,'REPLACE')
    o.modifiers.new('R6','ARMATURE').object=rig
    parts[name]=o
    V.clear();F.clear();UV.clear()
def join(a,b,cs):
    for i in range(len(a)):
        j=(i+1)%len(a)
        face([a[i],a[j],b[j],b[i]],cs if isinstance(cs,int) else cs[i])
# Secciones biseladas, con el frente hacia -Y en Blender.
def loft(x,rings,c,edge,side=None,paint=None,tilt=0):
    prev=None
    for n,row in enumerate(rings):
        y,w,f,b,r,*opt=row
        mid=x+(opt[0] if opt else 0)
        sec=[(-w+r,f),(w-r,f),(w,f+r),(w,b-r),(w-r,b),(-w+r,b),(-w,b-r),(-w,f+r)]
        a=pts([(mid+i,y+tilt*(mid+i),d) for i,d in sec])
        if prev is None:face(a,side if side!=None else c)
        else:
            color=c if side==None else side
            tone=c if not opt or len(opt)<2 else opt[1]
            cs=[tone,edge,color,edge,color,edge,color,edge]
            if paint:
                u,v,W,H,top,bot=paint
                def sample(i,Y):return (u+i*W,v+H*min(1,max(0,(Y-top)/(bot-top))))
                cs[0]=[sample(0,last),sample(1,last),sample(1,y),sample(0,y)]
            join(prev,a,cs)
        prev=a
        last=y
    face(prev,edge)
def box(x,y,z,w,f,b,c,e,side=None,r=3,paint=None,tilt=0):
    r=min(r,w*.55,(b-f)*.34,(z-y)*.26)
    h=r*.65
    loft(x,[(y,w-h,f+h,b-h,r*.7),(y+h,w,f,b,r),(z-h,w,f,b,r),(z,w-h,f+h,b-h,r*.7)],c,e,side,paint,tilt)
def ring(x,y,d,r,inner,thick,n,cs,aspect=1,phase=0):
    a=[]
    for R,Dp in [(r,d),(r-1,d-thick*.35),(inner+1,d-thick*.35),(inner,d),(inner,d+thick),(r,d+thick)]:
        a.append(pts([(x+R*cos(t),y+aspect*R*sin(t),Dp) for t in [2*pi*i/n+phase for i in range(n)]]))
    for i,p in enumerate(a):
        col=cs[i]
        join(p,a[(i+1)%len(a)],col)
def gem(x,y,d,r,c,edge,n=12):
    a=pts([(x+r*cos(i*2*pi/n),y+r*sin(i*2*pi/n),d) for i in range(n)])
    b=pts([(x+.76*r*cos(i*2*pi/n),y+.76*r*sin(i*2*pi/n),d-2.1) for i in range(n)])
    face(a,edge);join(a,b,edge);face(b,c)
# Mandíbula cuadrada, orejas y cuello.
loft(0,[(68,34,-31,31,6),(79,41,-38,38,4),(144,40.8,-38,38,4),(153,39.6,-37.7,36,3.5),(158,36,-36,33,3.5),(161,25,-33,30,4)],26,25,25,(27,10,474,600,76,159))
for s in (-1,1):
    loft(s*41,[(110,2,-6,5,1),(114,5,-10,8,2),(126,5,-9,7,2),(136,1.7,-4,4,1)],26,24,25)
    box(s*43.5,116,128,2,-10.5,-6,24,25,r=1)
finish(head,head)
box(0,153,200,36,-33,33,1,0,2,5)
loft(0,[(181,79,-33,35,5),(187,90,-40,40,5),(248,90,-40,40,5),(305,84,-39,39,4),(354,86,-41,41,4),(366,84,-40,39,5)],19,17,18,(540,12,464,500,181,366))
finish(tor,tor)
# Cuello de tela escalonado.
for j in range(3):
    a=[]
    for h,w in [(0,40),(3,42),(13,40),(16,38)]:
        a.append(pts([(w*sin(t),154+10*j+h+15*(1-abs(sin(t)))+2*sin(t*2+j),-w*cos(t)-1) for t in [i*pi/10 for i in range(20)]]))
    face(a[0],1);face(a[-1],0)
    for i in range(3):join(a[i],a[i+1],[3,2 if j==1 else 1,0][i])
finish('HighCollar',tor)
for s,label in [(-1,'Right'),(1,'Left')]:
    x=s*128
    box(x,183,278,36,-35,35,3,1,2,4,(420,662,150,210,183,278))
    box(x,272,326,31,-32,32,26,25,25,3,(608,658,148,85,272,326))
    box(x,316,349,34,-35,35,2,0,1,3)
    box(x,344,374,29,-31,31,1,0,2,4)
    finish(label+' Arm',label+' Arm')
    x=s*47
    loft(x,[(357,35,-33,33,3),(366,44,-38,38,4),(469,38,-37,37,4),(477,39,-38,38,4),(525,36,-34,34,4),(586,32,-31,31,4)],2,1,1,(15,658,164,272,360,524))
    finish(label+' Leg',label+' Leg')
    loft(x,[(512,36,-36,36,3),(518,37,-37,37,4),(551,35,-35,34,4),(556,33,-33,34,4),(561,35,-38,35,4),(571,36,-48,36,5),(578,36,-53,36,5),(595,36,-54,36,4)],19,17,18,(220,658,164,198,512,597))
    box(x,510,518,37,-37,37,18,22,17,2)
    box(x,593,602,37,-55,37,1,0,14,3)
    finish(label+'Boot',label+' Leg')
# Arnés, broche y cinturón
for s,label in [(-1,'Right'),(1,'Left')]:
    box(0,207,221,76,-47,-38,2,0,1,2.4,tilt=s*.40)
    box(0,209,210.6,66,-47.4,-46,4,3,r=.4,tilt=s*.40)
    finish(label+'Strap',tor)
ring(0,214,-50,15,8,5,16,[35,[36,36,37,36,35,37,35,36,37,36,35,37,38,37,35,36],0,0,0,1])
gem(0,214,-51,8,18,22,8)
finish('ChestClasp',tor)
box(0,316,339,85,-46,45,1,0,2,3,tilt=-.07)
box(0,319,321,78,-46.6,-45,3,2,r=.4,tilt=-.07)
for x in (-45,-26,-9,43,60):
    gem(x,327-x*.07,-47,2,0,2,8)
box(-49,320,360,6,-50,-45,2,0,1,1.5)
finish('Belt',tor)
for y in (313,336):
    box(14,y,y+5,16,-54,-47,37,35,36,1.4,tilt=-.07)
for x in (-1,29):
    box(x,315,339,2.5,-54,-47,37,35,36,1.2,tilt=-.07)
box(4,325,329,6,-55,-47,38,35,r=1)
finish('Buckle',tor)
box(-64,351,449,11,-43,-35,18,22,17,2)
box(-64,363,442,7,-44,-42,19,17,r=.55)
finish('BeltTail','Right Leg')
# Mechones sólidos con cresta, curvatura y cambio de tono.
def lock(base,mid,tip,w,h,tones,normal=(0,0,-1),glint=False):
    a,b,c=map(Vector,(base,mid,tip))
    axis=(c-a).normalized()
    u=axis.cross(Vector(normal))
    if u.length<.05:u=axis.cross(Vector((0,1,0)))
    u.normalize()
    n=u.cross(axis).normalized()
    prev=None
    for j,(t,r) in enumerate([(0,.56),(.35,1),(.68,.64),(.89,.26)]):
        p=(1-t)**2*a+2*(1-t)*t*b+t*t*c
        sec=[(-1,0),(-.23,1),(.25,.85),(1,0),(.36,-.77),(-.45,-.7)]
        ids=pts([p+r*(u*w*i+n*h*k) for i,k in sec])
        if not prev:face(ids,tones[0])
        else:
            T0,T1,T2,T3=tones
            join(prev,ids,[T1 if j<3 else T0,T3 if glint and j==2 else T2,T2 if j<3 else T1,T0,T0,T1])
        prev=ids
    end=pts([c])[0]
    for i in range(6):face([prev[i],prev[(i+1)%6],end],tones[0 if i!=1 else 1])
# Casquete y nuca
loft(0,[(45,21,-23,24,11),(56,41,-41,43,12),(70,49,-46,48,12),(79,47,-43,46,10),(82,43,-40,42,7)],2,1,1)
loft(0,[(67,43,-7,44,7),(90,47,-18,47,7),(135,44,5,45,8),(155,40,7,39,5)],1,2,2)
for s in [-1,1]:
    for j in range(5):
        lock((s*38,80,-28+j*15),(s*(53-j),91+j*3,-30+j*16),(s*(39+j*2),122+j*8,-23+j*17),10,8,(0,1,2,4),(s,0,0),j==2)
for j in range(3):
    for i in range(13):
        t=(i+.45*(j%2))*2*pi/13
        X,Z=cos(t),sin(t)
        r=[49,59,61][j]+random.uniform(-4,5)
        lock((X*16,60+13*j,Z*16),(X*46-9*Z,54+j*17,Z*44+9*X),
             (r*X+Z*4,[39,62,92][j]+random.uniform(-8,9),r*Z-X*4),13,11,
             (1,2,3,5) if j<2 else (0,1,2,3),(X,-1.2,Z),i%3==0)
for i in range(-3,4):
    lock((i*8,61,-32),(i*10+5,74,-40),(i*10-3,87+abs(i)*2,-42),9,6,(0,1,2,3))
for i in range(9):
    x=(i-4)*10
    lock((x*.72,74,34),(x*1.23-9,108,57),(x+4,153+random.uniform(-14,6),38),11,6,(0,1,2,3),(0,0,1),True)
# Flequillo dibujado por mechón, sin simetría axial.
for i,(x,y,u,v,X,Y,w) in enumerate([
    (0,66,-6,43,3,29,11),(4,54,14,43,11,34,6),(-6,61,-28,46,-31,32,9),
    (-9,59,-33,61,-54,47,11),(12,52,35,68,54,53,13),
    (-22,59,-38,75,-67,73,11),(23,63,46,78,65,79,10),(-29,72,-42,96,-62,92,9),
    (30,72,48,96,63,92,10),(-27,72,-49,85,-43,113,8),
    (26,67,45,83,41,113,8),(-15,61,-37,72,-35,102,9),
    (15,59,35,75,34,99,9),(-3,55,-21,75,-25,91,10),
    (0,63,-10,71,-9,93,9),(0,59,17,74,13,95,9),
    (4,58,27,69,23,88,7),(5,60,4,76,1,88,8)]):
    d=-48 if i<9 else -52
    lock((x,y-2,d+11),(u,v-4,d-10),(X,Y-(1 if i>10 else 0),d+6),w,7,(0,1,2,5) if i%3 else (1,2,3,6),glint=i in (0,2,4,5,6,11,15))
for j in range(2):
    for i in range(-4,5):
        x=i*10
        lock((x*.8,66+j*19,41),(x*1.18+11,87+j*20,63),(x*1.34+6,110+j*23+random.uniform(-10,7),46),13,8,(0,1,2,4),(0,0,1),i%4==1)
finish('Hair',head)
# Paños de doble cara cerrados, con pliegues convergentes.
def cloth(rows,tones,thick):
    a=[]
    for line in rows:
        p=pts(line)
        q=pts([(x,y,z+thick) for x,y,z in line])
        if a:
            A,B=a[-1]
            for i in range(len(line)-1):
                face([A[i],A[i+1],p[i+1],p[i]],tones[i])
                face([B[i],B[i+1],q[i+1],q[i]],max(8,tones[i]-1))
            for i in [0,-1]:face([A[i],B[i],q[i],p[i]],8)
        a.append((p,q))
    for p,q in (a[0],a[-1]):
        for i in range(len(p)-1):face([p[i],q[i],q[i+1],p[i+1]],8)
rows=[]
for y,w,back,depth in [(178,84,48,3),(228,88,52,5),(324,93,59,7),(402,114,74,9),(507,144,118,14),(581,159,152,15)]:
    row=[]
    for i in range(17):
        f=(i-8)/8
        wave=[0,.24,1,.48][i%4]
        row.append((f*w*(.7+.30*(y-178)/403+.30*f*f*(581-y)/403),y+(6*wave-16*f*f if y>550 else 0),back+depth*wave-(back-46)*abs(f)**5))
    rows.append(row)
cloth(rows,([9,11,10,8]*4),3)
finish('Cape',tor)
for s,label in [(-1,'Right'),(1,'Left')]:
    rows=[]
    for y,a,b,depth,back in [(178,47,92,-47,46),(239,49,94,-50,45),(315,54,96,-51,45),(352,82,104,-56,45),(369,93,109,-58,45),(391,94,116,-58,45),(464,96,137,-57,48),(542,107,169,-61,49),(583,115,161,-54,48)]:
        line=[]
        for i,(f,h) in enumerate([(0,0),(.08,0),(.39,-6),(.55,-2),(.68,6),(.78,2),(.88,11),(.96,27),(1,55),(.94,83),(.88,100)]):
            line.append((s*(a+f*(b-a)),y+([0,3,6,5,2,0,-2,-6,-18,-16,-11][i] if y>580 else 0),depth+(back-depth)*h/100))
        rows.append(line)
    cloth(rows,[8,10,11,10,9,10,9,8,9,8],2.4)
    finish(label+'Coat',tor)
# Cuello de pelo, tres hileras escalonadas y puntas superpuestas.
for s in [-1,1]:
    loft(76*s,[(157,18,-45,40,9),(175,36,-58,51,12),(199,34,-59,49,12),(224,24,-54,38,10),(247,17,-48,19,8)],31,30,31)
    for j in range(5):
        d=-43+22*j
        lock((s*54,182,d),(s*80,158,d-7),(s*(92+random.uniform(-7,8)),137+random.uniform(-6,8),d),14,14,(30,31,33,34),(s*.5,-1,0))
        lock((s*65,187,d),(s*96,165,d+4),(s*127,155+random.uniform(-8,10),d+2),16,14,(31,32,33,33),(s*.4,-1,0))
        lock((s*73,189,d),(s*104,176,d+4),(s*134,184+random.uniform(-8,7),d-4),14,12,(30,31,32,33),(s*.75,-1,0))
        lock((s*78,186,d),(s*108,195,d),(s*115,222+random.uniform(-10,7),d),13,11,(29,31,32,34),(s,0,0))
    for j in range(3):
        for i in range(5):
            x=53+11*i
            y=167+27*j+random.uniform(-12,7)
            d=-56-3*(2-j)
            tx=x+(i-1.5)*(9-3*j)
            lock((s*(65+(x-72)*.66),y,d+15),(s*(x+random.uniform(-7,8)),y+16,d-7),(s*tx,y+54+random.uniform(-11,10),d-2),14,8,
                 [(31,32,33,33),(30,31,32,33),(29,30,31,32)][j],glint=i%3==0)
    for x,y,X,Y in [(55,181,42,150),(63,175,71,139),(68,175,99,142),(73,178,117,161),(72,185,128,183),(83,187,121,208)]:
        lock((s*x,y,-52),(s*((x+X)/2),y-13,-76),(s*X,Y,-58),14,8,(31,32,33,33))
loft(0,[(155,48,31,53,7),(177,83,30,65,10),(208,74,32,65,9),(227,54,41,61,6)],31,30,31)
for j in range(2):
    for i in range(-7,8):
        x=i*12
        y=162+25*j+random.uniform(-10,9)
        lock((x*.92,y,49),(x+random.uniform(-7,7),y+24,77-j*3),(x*1.12,y+52+random.uniform(-9,9)-abs(i),62),15,12,(30,32-j,33-j,34),(0,0,1),i%3==1)
        if not j:lock((x*.8,182,50),(x,158,75),(x*1.2+7,145+random.uniform(-7,10),57),14,10,(31,32,33,33),(0,0,1))
finish('Fur',tor)
# Estudio ortográfico.
scene.world=bpy.data.worlds.new('Studio')
scene.world.use_nodes=True
bg=next(n for n in scene.world.node_tree.nodes if n.type=='BACKGROUND')
bg.inputs[0].default_value=(0,0,0,1)
scene.render.engine='CYCLES'
scene.cycles.samples=6
scene.cycles.use_denoising=False
scene.cycles.max_bounces=0
scene.render.film_transparent=True
scene.view_settings.view_transform='Standard'
scene.render.resolution_percentage=100
scene.render.image_settings.file_format='PNG'
def sun(name,rot,energy):
    l=bpy.data.lights.new(name,'SUN')
    l.energy=energy
    l.angle=.015
    ob=bpy.data.objects.new(name,l)
    studio.objects.link(ob)
    ob.rotation_euler=tuple(map(radians,rot))
    ob.location=(0,-6,8)
sun('Key',(44,-27,-18),1.32)
mat.cycles.emission_sampling='NONE'
cam=bpy.data.cameras.new('Portrait')
cam.type='ORTHO'
camera=bpy.data.objects.new('Portrait',cam)
studio.objects.link(camera)
scene.camera=camera
def view(az=0,el=0,scale=6.25,z=2.9,w=600,h=960):
    az,el=map(radians,(az,el))
    focus=Vector((0,0,z))
    camera.location=focus+Vector((sin(az)*cos(el),-cos(az)*cos(el),sin(el)))*15
    camera.rotation_euler=(focus-camera.location).to_track_quat('-Z','Y').to_euler()
    cam.ortho_scale=scale
    scene.render.resolution_x=w
    scene.render.resolution_y=h
def shot(name,*args):
    view(*args)
    scene.render.filepath=str(D/(name+'.png'))
    bpy.ops.render.render(write_still=True)
def light_texture():
    mat.node_tree.links.new(tex.outputs[0],bs.inputs['Emission Color'])
    bs.inputs['Emission Strength'].default_value=.79
light_texture()
print('STATS',len(parts),sum(len(o.data.loop_triangles) for o in parts.values()))
if 'preview' in sys.argv:
    scene.cycles.samples=12
    shot('Front')
    shot('Angle',42,6)
    shot('Back',173,3)
    shot('Face',0,0,1.85,4.94,650,650)
# Pruebas R6. Todos los ángulos se expresan en los ejes de la escena.
if 'test' in sys.argv or 'final' in sys.argv:
    from mathutils.bvhtree import BVHTree
    import numpy as np
    scene.render.fps=24
    frames={}
    def pose(frame,neck=(0,0,0),chest=(0,0,0),arms=(0,0),legs=(0,0),spread=(0,0),lift=0):
        frames[frame]={head:neck,tor:chest,'Right Arm':(arms[0],spread[0],0),'Left Arm':(arms[1],-spread[1],0),'Right Leg':(legs[0],0,0),'Left Leg':(legs[1],0,0),root:(0,0,0)}
        for key,ang in frames[frame].items():
            p=rig.pose.bones[key]
            B=p.bone.matrix_local.to_3x3()
            p.rotation_euler=(B.inverted() @ Euler(tuple(map(radians,ang))).to_matrix() @ B).to_euler()
            p.keyframe_insert(data_path='rotation_euler',frame=frame,group=key)
        p=rig.pose.bones[root]
        p.location=(0,0,lift)
        p.keyframe_insert(data_path='location',frame=frame,group=root)
    for idx,title in enumerate(['Cabeza','Brazos','Piernas','Caminata','Carrera','Salto','Combate','Ataque']):
        scene.timeline_markers.new(title,frame=1+idx*24)
        pose(1+idx*24)
    pose(8,(-6,0,-42));pose(17,(5,0,44))
    pose(33,arms=(-33,-44),spread=(72,85))
    pose(41,arms=(-102,-94),spread=(12,20))
    pose(56,legs=(16,-28));pose(65,legs=(-27,16))
    for i,s in enumerate([1,-1,1]):
        pose(77+8*i,arms=(-23*s,23*s),legs=(16*s,-16*s),spread=(6,6),lift=.01)
        pose(101+8*i,neck=(-9,0,0),chest=(12,0,0),arms=(-16-49*s,-16+49*s),legs=(-16+32*s,-16-32*s),spread=(11,11),lift=.15)
    pose(126,chest=(8,0,0),legs=(-17,-17),arms=(25,25))
    pose(133,neck=(-9,0,0),arms=(-58,-72),spread=(33,24),legs=(-45,10),lift=.57)
    pose(140,chest=(9,0,0),legs=(-19,-18),arms=(13,13))
    pose(157,neck=(-4,0,-17),chest=(6,0,18),arms=(-52,-79),legs=(-24,9),spread=(14,9))
    pose(175,neck=(3,0,-27),chest=(4,0,28),arms=(28,-64),legs=(-12,7),spread=(25,12))
    pose(181,neck=(-8,0,21),chest=(10,0,-24),arms=(-109,26),legs=(8,-32),spread=(6,12))
    pose(193)
    scene.frame_start=1;scene.frame_end=193
    action=rig.animation_data.action
    action.name='QA • R6'
    for layer in action.layers:
        for strip in layer.strips:
            for channel in strip.channelbags:
                for fc in channel.fcurves:
                    for key in fc.keyframe_points:key.interpolation='LINEAR'
    def coords(obj):
        points=np.empty(len(obj.data.vertices)*3,dtype=np.float32)
        obj.data.vertices.foreach_get('co',points)
        return np.c_[points.reshape(-1,3),np.ones(len(obj.data.vertices))]@np.array(obj.matrix_world).T
    scene.frame_set(1)
    original={n:coords(o) for n,o in parts.items()}
    # Mantener el pie de apoyo a nivel del suelo durante los ensayos.
    for f in range(1,194):
        scene.frame_set(f)
        low=100
        for side in ('Left','Right'):
            bone=rig.pose.bones[side+' Leg']
            shoe=original[side+'Boot']@np.array(bone.matrix@bone.bone.matrix_local.inverted()).T
            low=min(low,shoe[:,2].min())
        p=rig.pose.bones[root]
        p.location.z+=max(0,1-abs(f-133)/7)*.57-low
        p.keyframe_insert(data_path='location',index=2,frame=f,group=root)
    error=0
    contacts=defaultdict(list)
    for f in range(1,194):
        scene.frame_set(f)
        graph=bpy.context.evaluated_depsgraph_get()
        trees={}
        for n,obj in parts.items():
            ev=obj.evaluated_get(graph)
            bone=rig.pose.bones[obj.vertex_groups[0].name]
            measured=coords(ev)
            predicted=original[n]@np.array(bone.matrix@bone.bone.matrix_local.inverted()).T
            error=max(error,float(abs(predicted-measured).max()))
            if n in ('Cape','Left Leg','Right Leg','LeftBoot','RightBoot','RightCoat','LeftCoat'):
                trees[n]=BVHTree.FromPolygons(measured[:,:3].tolist(),[tuple(p.vertices) for p in obj.data.polygons])
        for outer in ('Cape','LeftCoat','RightCoat'):
            for leg in ('Left Leg','Right Leg','LeftBoot','RightBoot'):
                if trees[outer].overlap(trees[leg]):contacts[outer+' / '+leg].append(f)
    print('QA',error,{k:(len(v),v[:12]) for k,v in contacts.items()})
    assert error<1e-5
    scene.frame_set(1)
    samples=[17,33,56,85,109,133,157,181]
    if 'test' in sys.argv or 'shots' in sys.argv:
        for f,a in zip(samples,[0,0,62,45,-65,30,20,-33]):
            scene.frame_set(f)
            shot('Pose'+str(f),a,4,7,3.05,360,440)
    scene.frame_set(1)
    if 'final' in sys.argv:
        if contacts:raise ValueError(str(contacts))
        # Empaquetado para la galería y datos de conversión a juntas.
        import struct
        import zstandard
        import base64
        import xml.etree.ElementTree as ET
        doc=ET.Element('roblox',version='4')
        def item(parent,kind,name,value=None):
            child=ET.SubElement(parent,'Item',{'class':kind,'referent':'RBXZENON'+str(len(list(doc.iter('Item'))))})
            props=ET.SubElement(child,'Properties')
            ET.SubElement(props,'string',name='Name').text=name
            if value!=None:ET.SubElement(props,'string' if kind=='StringValue' else 'int64',name='Value').text=str(value)
            return child
        folder=item(doc,'Folder','Zenon')
        def encode(key,raw):
            data=base64.b64encode(zstandard.ZstdCompressor(level=14).compress(raw)).decode('ascii')
            chunks=[data[i:i+88000] for i in range(0,len(data),88000)]
            for i,v in enumerate(chunks):item(folder,'StringValue',key+'_'+str(i),v)
            item(folder,'IntValue',key+'Count',len(chunks))
        texels=np.empty(1024*1024*4,dtype=np.float32)
        tex.image.pixels.foreach_get(texels)
        encode('Atlas',np.rint(texels.reshape(1024,1024,4)[::-1]*255).astype(np.uint8).tobytes())
        item(folder,'IntValue','MeshCount',len(parts))
        def studio_pos(p):return [-p.x,p.z,p.y]
        table={'pivots':{n:studio_pos(world(p)) for n,p in pivot.items()},'parts':[]}
        for i,(name,obj) in enumerate(parts.items()):
            m=obj.data
            points={}
            indices=[]
            for tri in m.loop_triangles:
                for j in tri.loops:
                    p=obj.matrix_world@m.vertices[m.loops[j].vertex_index].co
                    u,v=m.uv_layers.active.data[j].uv
                    key=struct.pack('<5f',p.x,p.z,-p.y,u,1-v)
                    indices.append(points.setdefault(key,len(points)))
            encode('Mesh'+str(i),struct.pack('<II',len(points),len(indices))+b''.join(points)+struct.pack('<%dI'%len(indices),*indices))
            table['parts'].append([name,obj.vertex_groups[0].name])
        item(folder,'StringValue','RigMap',json.dumps(table))
        ET.ElementTree(doc).write(D/'ZenonMeshData.rbxmx',encoding='utf-8')
        meta={'frames':193,'samples':samples,'maxRigidError':error,'legClothContacts':dict(contacts),
              'triangles':sum(len(o.data.loop_triangles) for o in parts.values()),'meshes':len(parts),'bones':len(arm.bones),
              'dimensions':np.ptp(np.concatenate(list(original.values()))[:,:3],axis=0).tolist()}
        (D/'Validation.json').write_text(json.dumps(meta,indent=2))
        # El FBX sólo incluye la pose neutra y el color base.
        mat.node_tree.links.remove(bs.inputs['Emission Color'].links[0])
        bs.inputs['Emission Strength'].default_value=0
        bpy.ops.object.select_all(action='DESELECT')
        for ob in [rig,*parts.values()]:ob.select_set(True)
        result=bpy.ops.export_scene.fbx(filepath=str(D/'Zenon_R6.fbx'),use_selection=True,
            object_types={'MESH','ARMATURE'},axis_forward='-Z',axis_up='Y',use_triangles=True,
            add_leaf_bones=False,bake_anim=False,apply_unit_scale=True,apply_scale_options='FBX_SCALE_UNITS',
            path_mode='COPY',embed_textures=True,armature_nodetype='NULL')
        assert 'FINISHED' in result
        light_texture()
        tex.image.pack()
        tex.image.filepath='//Zenon_Color.png'
        bpy.ops.object.select_all(action='DESELECT')
        rig.select_set(True)
        rig.show_in_front=False
        studio.hide_viewport=True
        scene.render.filepath='//Preview/'
        view(0,0,6.24,2.91,1000,1600)
        scene.cycles.samples=24
        for area in bpy.context.screen.areas:
            if area.type=='VIEW_3D':
                space=area.spaces.active
                space.overlay.show_overlays=False
                space.shading.type='SOLID'
                space.shading.color_type='TEXTURE'
                space.shading.light='FLAT'
                space.region_3d.view_distance=8.6
                space.region_3d.view_location=(0,0,2.93)
                space.region_3d.view_rotation=Euler((pi/2,0,0)).to_quaternion()
                space.region_3d.view_perspective='ORTHO'
        bpy.ops.wm.save_as_mainfile(filepath=str(D/'Zenon_R6.blend'),relative_remap=False)
        if 'beauty' in sys.argv:
            studio.hide_viewport=False
            scene.cycles.samples=12
            shot('Front',0,0,6.24,2.91,850,1360)
            shot('Angle',38,6,6.35,2.88,850,1360)
            shot('Back',180,0,6.24,2.91,850,1360)
            shot('Face',0,0,1.95,4.92,850,850)
            shot('Profile',90,0,6.24,2.91,850,1360)

