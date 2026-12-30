"""Blender en segundo plano, con Reference.png como lÃ¡mina de referencia."""
import bpy, bmesh, sys, json, numpy as np
from pathlib import Path
from math import *
from mathutils import Vector, Matrix
assert bpy.app.background
op=bpy.ops
op.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
scene=bpy.context.scene
name='BC_DarkCaptain'
base=Path(__file__).resolve().parents[3]/'art'/'Characters'/name
def path(ext):
    return str(base/('R15' if ext.startswith('R15') else 'Previews' if ext.endswith('.png') and ext!='Atlas.png' else '')/(name+ext))
floor=766
scale=6/576
def pos(x,y,h): return Vector((x*scale,y*scale,(floor-h)*scale))
# Atlas de paneles proyectados y muestras de color para las caras oblicuas.
src=bpy.data.images.load(str(base/'Reference.png'))
assert tuple(src.size)==(2720,1530)
src.colorspace_settings.name='Non-Color'
pixels=np.empty(2720*1530*4,np.float32)
src.pixels.foreach_get(pixels)
ref=pixels.reshape(1530,2720,4)[::-1]
atlas=np.ones((1024,1024,4),np.float32)

# Paneles y colores muestreados de la lÃ¡mina suministrada.
atlas[:470,:480]=ref[320:790,60:540]
atlas[:470,480:970]=ref[320:790,580:1070]
atlas[490:750,:260]=ref[965:1225,108:368]
atlas[490:760,270:550]=ref[990:1260,1350:1630]
atlas[490:760,560:950]=ref[990:1260,940:1330]
colors='21201e 302f2b 151514 403f39 ecc7a2 bd9574 e4e6eb b4bbc5 29282a 34322e 222123 17171b 604432 865f3f b89e66 483223 323037 1e1d21 484541 999491 715038 927653 453328 d7c6a6'.split()
for i,col in enumerate(colors):
    x=i%14*70;y=810+i//14*72
    atlas[y:y+70,x:x+70,:3]=np.array(list(bytes.fromhex(col)))/255
img=bpy.data.images.new('CaptainAtlas',1024,1024,alpha=False)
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
    obj['owner']=part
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


joints={'LowerTorso':('HumanoidRootPart','Root',0,561),'UpperTorso':('LowerTorso','Waist',0,505),'Head':('UpperTorso','Neck',0,361)}
def tube(label,points,widths,c,normal=(0,-1,0),depth=.64,n=8):
    pts=list(map(Vector,points))
    rows=[]
    for i,(p,w) in enumerate(zip(pts,widths)):
        axis=(pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]).normalized()
        u=axis.cross(Vector(normal)).normalized()
        if u.length<.1:u=axis.orthogonal().normalized()
        v=axis.cross(u)
        rows.append([tuple(p+w*(u*cos(a)+depth*v*sin(a))) for a in np.arange(n)*tau/n])
    return rings(label,rows,c)


part='Head'
def front(x,h):return (254+x,h-320)
def back(x,h):return (703-x,h-320)
block('Face',0,[(249,44,41,8),(265,55,52,11),(340,55,52,11),(354,51,48,10),(364,40,38,9)],4,lambda x,h:(130+2.4*x,clamp(588+(h-303)*2.34,495,742)),edge=4)
tube('Stick',[(10,-51,338),(23,-73,352)],[2,2],23,depth=1)
angles=np.arange(20)*tau/20
# El casquete sigue las sienes y cubre la nuca sin bajar sobre la frente.
def scalp(a,r,h,b):
    return (r*copysign(abs(sin(a))**.76,sin(a)),4-r*copysign(abs(cos(a))**.76,cos(a)),h+b*(1-cos(a)))
rings('HairBase',[[scalp(a,r,h,b) for a in angles] for r,h,b in [(14,219,0),(47,231,0),(61,251,4),(62,259,32),(56,264,41),(43,261,45)]],0)

# Mechones de sección asimétrica con una arista iluminada y el envés en sombra.
def lock(label,controls,width,normal,tone=1,depth=.76):
    a,b,c,d=map(Vector,controls)
    rows=[]
    for t,w in [(0,.27),(.23,.79),(.44,1),(.66,.73),(.84,.36),(1,.015)]:
        u=1-t
        center=a*u**3+3*b*t*u*u+3*c*t*t*u+d*t**3
        tangent=((b-a)*u*u+2*(c-b)*u*t+(d-c)*t*t).normalized()
        lateral=tangent.cross(Vector(normal)).normalized()
        outer=lateral.cross(tangent)
        rows.append([tuple(center+width*w*(lateral*x+outer*y*depth)) for x,y in
                    [(-1,0),(-.48,.74),(.13,1),(.87,.33),(1,0),(0,-.82)]])
    def shade(i,*_):
        if i>=30:return 2
        return [0,3 if tone and i//6 in (1,2) else tone,tone,0,2,2][i%6]
    rings(label,rows,shade)

# Cresta central con puntas desiguales y entradas en V.
for i,(x,b,c,end,h) in enumerate([
    (-34,-52,-61,-76,240),(-28,-45,-52,-45,209),(-21,-36,-40,-27,216),
    (-12,-23,-24,-14,201),(-2,-11,-7,5,190),(7,14,25,19,199),
    (14,24,42,34,212),(22,39,46,57,227),(32,48,58,72,237)]):
    q=abs(x)/34
    lock('Forelock',[(x,-54+q*8,270-q*4),(b,-64+q*15,248),(c,-44+q*20,h+19),(end,-65+q*54,h)],13-4*q,(0,-1,0),1,.98)
for s in (-1,1):
    # Capas que se abren hacia los lados y vuelven hacia atrás.
    for i,(start,peak,end,tip,y) in enumerate([
        (252,218,224,61,33),(258,231,231,79,61),(270,240,257,89,57),
        (278,254,276,91,72),(286,269,293,88,86),(297,287,311,80,78),
        (309,304,326,71,70),(320,320,346,65,65)]):
        shift=(i%3-1)*(3 if s<0 else -2)
        lock('Windswept',[(s*(31+min(i*4,22)),-44+i*4,start),
           (s*(60-i*.7),-50+i*5,peak),(s*(70-i*2),19,end+shift+18),
           (s*tip,y,end+shift)],14 if i<6 else 12,(s,-.48,0),int(i<5),.85)
    for j in range(5):
        lock('HindLock',[(s*44,-9,237+j*16),(s*69,23,233+j*17),
                         (s*(67-j*3),47,272+j*17),(s*(80-j*6),83-j*3,253+j*26)],
                         20,(s,.38,0),int(j<3))
    for i in range(4):
        z=264+i*8
        lock('Temple',[(s*39,-47,z),(s*53,-47,z-13),(s*65,-28,z+4),(s*(80-i*3),-5,z+7+i*3)],9,(s,-1,0))
    for i in range(3):
        lock('Sideburn',[(s*51,-33,278+i*8),(s*57,-39,293+i*7),(s*56,-24,293+i*10),(s*53,-29,309+i*9)],7,(s,-.6,0),0)
block('Undercoat',0,[(236,42,26,12,28),(266,60,36,13,27),(325,58,31,11,31),(350,48,20,9,42)],0,edge=2)
# Dos filas alternadas en la nuca y un remolino alto.
for i in range(-4,5):
    x=i*13
    q=abs(i)/4
    lock('Nape',[(x*.9,43,273),(x*1.22,70,293),(x*1.07,64,333-q*18),(x*1.09+4,70,368-q*16-9*(i%2))],16,(0,1,0),0)
    lock('BackLayer',[(x*.5,24,229),(x*1.01,69,225+q*15),(x*1.38,88,274),(x*1.31-9,75,317-22*q-12*(i%2))],19,(0,1,0),1)
for i in range(-3,4):
    lock('Crown',[(i*8,-42,250),(i*15,-13,179+abs(i)*6),(i*18,28,242),(i*22+3,79,206+abs(i)*11+8*(i%2))],17,(0,0,-1))
part='UpperTorso'
box('Neck',0,339,385,35,34,4,8,edge=4)
def tank(x,h):return (405+1.18*x,520+(h-360)*1.13)
box('Undershirt',0,361,512,96,48,6,6,front=tank,edge=7)
for s in [-1,1]:
    tube('ShoulderStrap',[(-60,s*64,396),(10,s*54,381),(55,s*52,366),(68,s*37,359),(69,0,359)],[5]*5,8)
    tube('Harness',[(-53,s*61,401),(17,s*52,428),(91,s*51,450),(97,s*40,450),(97,0,450)],[5]*5,8)
# Capa con pliegues sobre el hombro y orillo desgarrado.
hem=[(-235,513),(-215,486),(-217,510),(-204,502),(-199,480),(-186,476),(-172,481),(-175,496),(-152,488),(-135,471),(-122,473),(-118,490),(-103,484),(-92,476),(-84,477),(-75,463),(-69,465),(-63,473),(-54,450),(-39,396)]
for start,end,part in [(0,10,'RightUpperArm'),(9,20,'UpperTorso')]:
    rows=[]
    for i,(x,h) in enumerate(hem[start:end]):
        z=np.interp(x,[-235,-194,-106,-72,-39],[502,354,353,346,388])+3*sin((start+i)*4)
        d=62+3*sin((start+i)*3.7)
        rows.append([(x,-d,z),(x,-d-7,h),(x,-d+1,h-2),(x,-d+8,z+9),(x,d-8,z+9),(x,d-1,h-2),(x,d+7,h),(x,d,z)])
    rings('TornMantle',rows,lambda j,x,y,h:front(x,h) if j<8*(len(rows)-1) and j%8==0 and -135<=hem[start+j//8][0]<-63 else 9 if j//8%3==0 else 8 if j%8 in (0,6,7) else 10)
box('MantleLining',-133,361,455,26,56,8,9,edge=10)
part='LowerTorso'
box('Waist',0,501,566,97,49,16,5,edge=17)
box('Belt',0,521,541,102,54,13,4,edge=15)
box('Clasp',0,520,542,18,6,19,4,-56,edge=18)
for s in [-1,1]:
    tube('CrossBelt',[(-99,0,543),(-96,s*52,543),(0,s*55,556),(96,s*52,572),(99,0,572)],[8]*5,13,depth=.43)
    box('BeltLoop',s*53,518,544,5,5,15,2,-54,edge=20)
tube('BeltTail',[(-47,-55,521),(-54,-65,566),(-65,-67,607),(-69,-69,642)],[9]*4,13,depth=.36)
box('SideCase',-107,522,588,11,24,20,3,edge=15)
box('Pouch',71,519,570,22,15,20,4,59,edge=15)
box('PouchFlap',71,520,547,21,5,13,3,75,edge=15)
box('Stud',71,538,543,3,2,14,1,80,edge=14)
def blade(t):return (97+.18*t,-65+t,532+.56*t)
for label,l,r,c,w in [('Scabbard',4,254,17,11),('Grip',-90,-4,8,8),('Pommel',-96,-88,14,8),('Guard',-4,4,18,22),('Collar',5,21,21,12)]:
    tube(label,[blade(l),blade(r)],[w,w],c,(1,0,0),.8,12)
for t in range(-82,-8,12):
    x,y,h=blade(t)
    for s in [-1,1]:
        tube('GripDiamond',[(x+s*6,y-4,h-2),(x+s*6,y,h),(x+s*6,y+4,h+2)],[.4,3,.4],14,(1,0,0),.42,4)
box('SwordFrog',97,529,562,14,20,15,4,-37,edge=22)


for side,s in [('Left',1),('Right',-1)]:
    for limb,parent,motor,x,h in [('UpperArm','UpperTorso','Shoulder',146,409),('LowerArm',side+'UpperArm','Elbow',201,409),('Hand',side+'LowerArm','Wrist',257,409),('UpperLeg','LowerTorso','Hip',49,561),('LowerLeg',side+'UpperLeg','Knee',49,669),('Foot',side+'LowerLeg','Ankle',49,737)]:
        joints[side+limb]=(parent,side+motor,s*x,h)
    x=146*s
    part='UpperTorso'
    rings('ShoulderJoint',[[(u*s,38*cos(a),409+38*sin(a)) for a in angles] for u in (89,144)],4)
    for limb,h,r,top,end in [('UpperArm',409,43,361,469),('LowerArm',464,44,459,525),('Hand',520,32,515,560)]:
        part=side+limb
        box(limb,x,top,end,47,47,4,5,edge=4)
        rings('Socket',[[(x+u,r*cos(a),h+r*sin(a)) for a in angles] for u in (-42,42)],4)
        pivot=pos(x,0,409)
        for obj in groups[part]:
            obj.data.transform(Matrix.Translation(pivot)@Matrix.Rotation(-s*pi/2,4,'Y')@Matrix.Translation(-pivot))
    x=49*s
    part=side+'UpperLeg'
    box('Trousers',x,557,675,48,48,12,5,front=lambda a,h:front(a,max(h,577)),back=lambda a,h:back(a,max(h,580)),edge=15)
    part=side+'LowerLeg'
    box('Boot',x,669,743,46,47,8,4,front=front,back=back,edge=10)
    block('Cuff',x,[(671,47,49,4),(694,49,50,4),(698,48,50,4)],8,front=front,back=back,edge=10)
    box('Rim',x,693,697,48,50.6,14,1,front=front,edge=14)
    part=side+'Foot'
    box('Toe',x,731,764,47,56,8,6,-9,front=front,edge=10)
    box('Sole',x,757,766,47,56,11,2,-9,edge=11)
    for limb,h,r,c in [('UpperLeg',561,41,12),('LowerLeg',669,41,12),('Foot',737,24,8)]:
        part=side+limb
        rings('Joint',[[(x+u,r*cos(a),h+r*sin(a)) for a in angles] for u in (-41,41)],c)
exec(Path(__file__).with_name('pipeline.py').read_text(encoding='utf8'))

