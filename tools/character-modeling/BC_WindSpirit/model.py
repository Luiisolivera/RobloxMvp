"""Blender en segundo plano, con la lámina de referencia como argumento tras --."""
import bpy, bmesh, sys, json, numpy as np
from pathlib import Path
from math import *
from mathutils import Vector, Matrix
assert bpy.app.background
op=bpy.ops
op.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
scene=bpy.context.scene
name='BC_WindSpirit'
base=Path(__file__).resolve().parents[3]/'art'/'Characters'/name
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

# Paneles de la lámina: vestimenta, rostro, pierna, grimorio y espalda.
atlas[:430,:420]=ref[930:1360,860:1280]
atlas[:280,425:705]=ref[1030:1310,525:805]
atlas[:360,710:910]=ref[990:1350,2030:2230]
atlas[440:640,:340]=ref[970:1170,2300:2640]
atlas[440:800,350:730]=ref[370:730,638:1018]
atlas[645:795,:340]=ref[365:515,122:462]
colors='1a191c 242326 111114 363539 e4c3a4 c49b7c f0efee c9c8c8 302e2b 1c1c1b 345075 223755 dfcbab b7a07b d0ae64 9f5044 74492f 482e20 23512e 81b964 e6dfbd 405d84 2a292c 62503a'.split()
for i,col in enumerate(colors):
    x=i%14*70;y=810+i//14*72
    atlas[y:y+70,x:x+70,:3]=np.array(list(bytes.fromhex(col)))/255
img=bpy.data.images.new('WindAtlas',1024,1024,alpha=False)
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
part='Head'
block('Face',0,[(268,41,40,10),(280,53,48,12),(298,56,51,12),(359,56,51,12),(379,51,47,11),(386,41,40,10)],4,front=lambda x,h:(566+x*2.12,138+(h-326)*2.02),edge=4)
def lock(label,points,widths,normal,c=0):
    rows=[]
    pts=list(map(Vector,points))
    for i,(p,w) in enumerate(zip(pts,widths)):
        axis=(pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]).normalized()
        u=axis.cross(Vector(normal)).normalized()
        v=axis.cross(u)
        rows.append([tuple(p+w*(u*cos(a)+v*.65*sin(a))) for a in np.arange(6)*tau/6])
    rings(label,rows,lambda i,*p: (1 if i%6 in (1,4) else c) if label.startswith('Hair') else c)
rings('HairBase',[[radial(a,r,h+drop*(1-cos(a))/2) for a in np.arange(24)*tau/24] for r,h,drop in [(4,245,0),(41,250,0),(63,272,0),(69,294,23),(63,295,73),(41,292,69)]],2)
for i in range(19):
    a=.89+i*(tau-1.78)/18
    x,y=sin(a),-cos(a)
    def pt(r,h,d=0):return (x*r-y*d,y*r+x*d,h)
    end=370-37*max(0,cos(a)*1.5)+6*sin(17*a)
    lock('HairNape',[pt(49,282),pt(64,312),pt(64,end-19),pt(63,end,7)],[10,18,14,.25],(x,y,0),2)
    h=318+10*sin(9*a)
    lock('HairLayer',[pt(9,249),pt(41,256,3),pt(64,275,5),pt(73,h-10,8),pt(90 if i%3==0 else 75,h,15)],[8,21,19,12,.25],(x,y,-.6))
for s in (-1,1):
    for x,z,end in [(32,323,55),(49,344,48),(59,314,92),(62,340,79)]:
        lock('HairTemple',[(6*s,-19,249),(x*.73*s,-43,261),(x*s,-54,283),((x+end)*.5*s,-56,z-10),(end*s,-49,z)],[9,18,15,7,.2],(.35*s,-1,-.5))
    lock('HairFringe',[(0,-18,247),(5*s,-48,259),(9*s,-61,283),(4*s,-64,311),(-13*s,-63,338)],[7,15,15,8,.22],(0,-1,-.4))
    lock('HairWing',[(12*s,1,260),(39*s,1,249),(52*s,4,246),(61*s,7,235+9*s)],[12,11,6,.2],(0,-1,0))
lock('HairFlame',[(6,3,258),(-6,8,242),(-18,15,224),(-20,21,210),(-17,25,194)],[13,21,14,7,.2],(0,-1,0))
lock('HairCurl',[(14,3,255),(21,4,237),(19,9,225),(11,13,213)],[8,6,4,.2],(0,-1,0))
part='LowerTorso'
def tunic(x,h):return (210+x*1.62,clamp(403+(h-580)*1.64,212,399))
box('Waist',0,512,580,91.8,44.6,6,5,front=tunic,edge=7)
box('LeatherBelt',0,531,548,93,47,8,2,front=tunic,edge=9)
box('Clasp',0,528,551,30,3,14,1,-50,front=tunic,edge=13)
box('Case',-103,530,594,12,23,16,3,-21,edge=17)
box('CaseFlap',-103,534,554,10,3,14,1,-45,edge=13)
lock('CaseStrap',[(-102,-42,567),(-80,-49,562),(-51,-48,546)],[5,6,5],(0,-1,0),16)
part='UpperTorso'
block('Jacket',0,[(387,90,43,5),(485,92,45,5),(526,92,45,5)],6,front=tunic,edge=7)
box('Neck',0,366,409,33,33,4)
# Capa con pliegues y forro cerrado.
rows=[]
for t in [0,.25,.6,1]:
    line=[]
    for u in np.linspace(-1,1,17):
        line.append((u*(96+84*t**1.3),48+65*t**2.3+(2+10*t)*cos(3*pi*u),402+309*t+7*t*cos(2*pi*u)))
    rows.append(line+[(x,y+4,h) for x,y,h in line[::-1]])
rings('Cape',rows,lambda i,x,y,h:(540-.91*x,clamp(h,488,695)-370+440) if 17<=i%34<33 and i<102 else 11)


def mantle(label,xs):
    rows=[]
    for x in xs:
        h=np.interp(abs(x),[0,43,93,115,144,160],[492,489,472,463,429,383])
        rows.append([(x,-54,380 if label=="Shoulder" else 381),(x,-64,h),(x,-43,h-3),(x,-43,395),(x,43,395),(x,43,h-3),(x,64,h),(x,54,380 if label=="Shoulder" else 381)])
    def paint(i,x,y,h):
        if i>=8*(len(xs)-1):return 12
        if i%8==0:
            return (170+x*.98,clamp(h,383,490)+280)
        if i%8==6:return (540-x*.975,clamp(h,386,489)+70)
        return 12 if i%8==7 else 13
    rings(label,rows,paint)
# Panel frontal proyectado, con capucha y borlas en volumen.
mantle('Mantle',[-99,-80,-55,-43,-20,0,20,43,55,80,99])
rings('Hood',[[ (w*sin(a),y+d*cos(a),h) for a in np.arange(12)*tau/12] for w,y,d,h in [(72,57,14,384),(67,68,17,401),(41,74,16,435),(6,75,6,456)]],12)
rings('Fur',[[ (r*sin(a),-.85*r*cos(a),h+16*cos(a)**2) for a in np.arange(40)*tau/40] for r,h in [(57,359),(78,364),(82,374),(72,387),(53,385)]],10)
for j in range(36):
    a=j*tau/36
    lock('Tuft',[(r*sin(a),-.85*r*cos(a),h+16*cos(a)**2) for r,h in [(65,380),(77,371),(84,359+4*sin(7*a))]],[8,8,.25],(sin(a),-cos(a),-1),10 if j%3 else 21)
for x in [-72,-57]:
    lock('Tassel',[(-55,-59,412),(x,-64,451),(x,-66,472),(x,-67,482),(x,-67,496)],[2,2,3,5,.25],(0,-1,0),10)
for side,s in [('Left',1),('Right',-1)]:
    for limb,parent,motor,x,h in [('UpperArm','UpperTorso','Shoulder',97,432),('LowerArm',side+'UpperArm','Elbow',173,432),('Hand',side+'LowerArm','Wrist',226,432),('UpperLeg','LowerTorso','Hip',46,581),('LowerLeg',side+'UpperLeg','Knee',46,674),('Foot',side+'LowerLeg','Ankle',46,737)]:
        joints[side+limb]=(parent,side+motor,s*x,h)
    part=side+'UpperArm'
    box('Sleeve',132*s,387,477,47,44.6,6,4,edge=7)
    mantle('Shoulder',[s*x for x in [96,115,132,144,155,159]])
    part=side+'LowerArm'
    box('Forearm',198*s,386.6,477.4,31,45,6,4,edge=7)
    for x,w,c in [(188,6,15),(202,8,14),(217,7,10),(226,2,6)]:
        box('Band',x*s,385.8-w*.04,478+w*.04,w,46,c,1,edge=c)
    part=side+'Hand'
    box('Palm',234*s,387,477,11,45,4,4,edge=5)
    if s==1:
        # El libro abierto levita junto a la palma izquierda.
        for sign in [-1,1]:
            for label,y,d,w,c in [('Binding',-94,3,48,18),('Paper',-101,4,46,20),('Flyleaf',-106,1,45,18)]:
                line=[]
                for u in (0,w):
                    line.append([(235+sign*u,y+v+u*.29,h-u*.21) for v,h in [(-d,441),(d,441),(d,480),(-d,480)]])
                rings(label,line,lambda i,x,b,h:(174+(x-235)*2.65,510+(h-441+abs(x-235)*.21)*2) if i==3 and label=='Flyleaf' else c)
        box('Spine',235,440,482,4,8,18,2,-100,edge=19)
    def leg(a,h):return (810+(a-46*s)*1.65,clamp(13+(h-580)*1.75,17,332))
    for limb,h,t,c in [('UpperLeg',579,681,6),('LowerLeg',667,744,8),('Foot',729,766,8)]:
        part=side+limb
        box('Uniform'+limb,46*s,h,t,45.6 if limb=='Foot' else 45.9,45.5 if limb=='Foot' else 46,c,5,-4 if limb=='Foot' else 0,front=leg,edge=c)
        if limb=='LowerLeg':
            box('Knee',46*s,668,683,46.15,46.4,6,2,front=leg,edge=7)
            box('BootTrim',46*s,697,701,46,46.5,14,1,front=leg,edge=14)
        if limb=='Foot':box('Sole',46*s,758,766,46,51,9,2,-4,edge=9)
    for limb,x,h,r in [('UpperArm',97,432,38),('LowerArm',173,432,42),('Hand',226,432,17),('UpperLeg',46,581,37),('LowerLeg',46,674,39),('Foot',46,737,24)]:
        part=side+limb
        arm=limb.endswith('Arm') or limb=='Hand'
        rings('Socket',[[((x+u)*s,r*cos(a),h+r*sin(a)) if not arm else ((x+r*cos(a))*s,u,h+r*sin(a)) for a in np.arange(16)*tau/16] for u in [-40,40]],8 if limb=='Foot' else 6)
for piece in groups['LeftHand']:
    if piece.name.startswith(('Paper','Binding','Flyleaf','Spine')):
        piece.data.transform(Matrix.Translation(Vector((42,-20,-30))*scale))
for owner,items in groups.items():
    for obj in items:obj['owner']=owner
exec(Path(__file__).with_name('pipeline.py').read_text(encoding='utf8'))

