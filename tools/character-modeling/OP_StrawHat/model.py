"""Blender en segundo plano, con Reference.png como lámina de referencia."""
import bpy, bmesh, sys, json, numpy as np
from pathlib import Path
from math import *
from mathutils import Vector, Matrix
assert bpy.app.background
op=bpy.ops
op.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
scene=bpy.context.scene
name='OP_StrawHat'
base=Path(__file__).resolve().parents[3]/'art'/'Characters'/name
def path(ext):
    return str(base/('R15' if ext.startswith('R15') else 'Previews' if ext.endswith('.png') and ext!='Atlas.png' else '')/(name+ext))
floor=945
scale=6/708
def pos(x,y,h): return Vector((x*scale,y*scale,(floor-h)*scale))
# Atlas de paneles proyectados y muestras de color para las caras oblicuas.
src=bpy.data.images.load(str(base/'Reference.png'))
assert tuple(src.size)==(2720,1530)
src.colorspace_settings.name='Non-Color'
pixels=np.empty(2720*1530*4,np.float32)
src.pixels.foreach_get(pixels)
ref=pixels.reshape(1530,2720,4)[::-1]
atlas=np.ones((1024,1024,4),np.float32)

# Paneles y colores muestreados de la lámina suministrada.
atlas[:530,:530]=ref[440:970,15:545]
atlas[:530,530:1010]=ref[440:970,555:1035]
atlas[540:710,:170]=ref[1120:1290,690:860]
atlas[530:810,180:460]=ref[1060:1340,102:382]
atlas[540:712,470:720]=ref[1150:1322,1190:1440]
atlas[540:655,730:825]=ref[1205:1320,2450:2545]
colors='191719 242224 100f11 323032 f3c89f be8b69 c53c3a 942526 651c20 e3bd77 eccb85 b58b52 72482b e6b63c f7d666 b67b23 496b98 324e76 e4e6eb b0b8c7 916e48 c8a371 4b3628 f2c76f'.split()
for i,col in enumerate(colors):
    x=i%14*70;y=810+i//14*72
    atlas[y:y+70,x:x+70,:3]=np.array(list(bytes.fromhex(col)))/255
img=bpy.data.images.new('StrawAtlas',1024,1024,alpha=False)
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


joints={'LowerTorso':('HumanoidRootPart','Root',0,694),'UpperTorso':('LowerTorso','Waist',0,624),'Head':('UpperTorso','Neck',0,459)}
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
def face(x,h):return (87+x*1.065,540+clamp(h-307,19,154))
block('HeadBase',0,[(313,55,49,11),(328,68,60,14),(348,73,64,15),(432,73,64,15),(451,68,60,12),(461,54,48,9)],4,front=face,edge=4)
rings('HairCap',[[radial(a,r,h+dip*(1-cos(a))*.5) for a in np.arange(28)*tau/28] for r,h,dip in [(12,274,0),(65,284,0),(74,324,0),(77,341,52),(72,336,97)]],2)
for j,a in enumerate(np.linspace(.82,tau-.82,21)):
    x,y=sin(a),-cos(a)
    def pt(r,h,d=0):return (r*x-y*d,r*y+x*d,h)
    end=440-49*max(0,cos(a)*1.6)+9*cos(j*3)
    tube('NapeLock',[pt(58,321),pt(71,360),pt(78,end-22,3),pt(78,end,9)],[14,20,16,.3],j%2,(x,y,0))
    tube('Layer',[pt(58,307),pt(68,341),pt(81,365),pt(105 if j%3==0 else 87,384+14*sin(j),9)],[12,23,18,.3],0,(x,y,-.3))
for sign in (-1,1):
    for i,(x,y,h) in enumerate([(63,-53,394),(74,-31,409),(76,15,411),(65,49,427),(49,62,435)]):
        tube('Temple',[(x*.75*sign,y*.72,312),(x*sign,y,353),(x*sign,y,h-18),((x+4)*sign,y+4,h)],[10,17,14,.18],i%2,(x*sign,y,0))
for i,(root,tip,end) in enumerate([(-58,-69,410),(-43,-52,385),(-27,-20,367),(-7,15,381),(16,37,364),(39,57,383),(60,67,399)]):
    tube('Fringe',[(root*.6,-44,290),(root,-68,321),((root+tip)/2,-73,342),(tip,-71,end)],[10,18,12,.18],i%2)
# Ala inclinada, cinta y copa. La tapa inferior tiene su propio color.
def hat(label,steps,c):
    def paint(i,x,y,h):
        if i>=16*(len(steps)-1):return c
        if label=='StrawHat' and i//16 in (0,1,2,3,4,5):
            return (320+x*.91,670+y*.91)
        return c
    rings(label,[[(r*sin(a),-r*cos(a),h-r*cos(a)*.21) for a in np.arange(16)*tau/16] for r,h in steps],paint)
hat('StrawHat',[(5,239),(35,243),(62,258),(78,280),(89,317),(119,328),(147,342),(147,349),(115,339),(78,331)],11)
hat('Ribbon',[(83,297),(85,298),(91,320),(90,322)],6)
hat('RibbonEdge',[(89,318),(92,320),(92,323)],8)
hat('BrimEdge',[(146,345),(148,346),(147,350)],12)
part='UpperTorso'
def chest(x,h):return (264+x,clamp(h,461,645)-440)
def back(x,h):return (769-x,h-440)
box('Neck',0,438,484,42,40,4)
block('OpenJacket',0,[(457,106,49,7),(467,114,55,8),(566,113,55,8),(622,114,55,7),(636,117,56,7)],6,front=chest,back=back,edge=7)
for i in range(4):
    h=516+i*32
    x=-53-i*3
    tube('Button',[(x,-55,h),(x,-58,h),(x,-60,h)],[6,6,4],23,(0,0,1),1,12)
part='LowerTorso'
box('JacketHem',0,618,666,116,54.5,6,5,front=lambda x,h:(264+x,h-440),back=back,edge=7)
box('Sash',0,648,697,115,57,13,5,front=lambda x,h:(264+x,clamp(h,652,691)-440),back=back,edge=15)
rows=[]
for h,x,w,y in [(645,58,8,-56),(655,66,16,-63),(696,74,17,-72),(743,79,24,-76),(772,84,35,-79),(790,78,24,-81)]:
    rows.append([(x-w,y,h),(x+w,y,h),(x+w,y+10,h),(x-w,y+10,h)])
rings('SashKnot',rows,lambda i,x,y,h:(clamp(264+x,317,381),clamp(h,651,780)-440) if i%4==0 and i<20 else 13)
# Bolsa de cordón y parche en la parte posterior.
rings('CoinBag',[[(-97+r*sin(a),65+r*.64*cos(a),h) for a in np.arange(12)*tau/12] for h,r in [(637,17),(652,10),(664,13),(698,29),(715,21),(721,9)]],lambda i,x,y,h:(776-(x+97)*.68,558+(h-637)*.9) if y>65 else 21)
tube('BagCord',[(-61,52,652),(-85,68,653),(-107,72,653),(-116,64,653)],[4]*4,22,(0,0,1))


for side,s in [('Left',1),('Right',-1)]:
    for limb,parent,motor,x,h in [('UpperArm','UpperTorso','Shoulder',171,514),('LowerArm',side+'UpperArm','Elbow',240,514),('Hand',side+'LowerArm','Wrist',316,514),('UpperLeg','LowerTorso','Hip',58,697),('LowerLeg',side+'UpperLeg','Knee',58,823),('Foot',side+'LowerLeg','Ankle',58,902)]:
        joints[side+limb]=(parent,side+motor,s*x,h)
    x=171*s
    part='UpperTorso'
    rings('ShoulderJoint',[[(u*s,44*cos(a),514+44*sin(a)) for a in np.arange(20)*tau/20] for u in (98,165)],6)
    part=side+'UpperArm'
    def sleeve(a,h):return (clamp(264+a,383 if s>0 else 42,486 if s>0 else 142),clamp(h,462,615)-440)
    box('Sleeve',x,457,590,56,56,6,7,front=sleeve,edge=7)
    part=side+'LowerArm'
    box('Forearm',x,576,669,54,53,4,5,edge=5)
    angles=np.arange(24)*tau/24
    rings('FlaredCuff',[[(x+r*copysign(abs(sin(a))**.32,sin(a)),-r*copysign(abs(cos(a))**.32,cos(a)),h+wave*cos(a*8)) for a in angles] for h,r,wave in [(570,56,0),(589,60,2),(628,67,5),(632,65,5),(624,51,2)]],lambda i,*_:7 if i%3==0 else 6 if i<48 else 8)
    part=side+'Hand'
    box('Hand',x,650,699,55,54,4,7,edge=5)
    for limb,h,r,c in [('UpperArm',514,48,6),('LowerArm',583,50,6),('Hand',659,33,4)]:
        part=side+limb
        rings('Socket',[[(x+u,r*cos(a),h+r*sin(a)) for a in angles] for u in (-49,49)],c)
        pivot=pos(x,0,514)
        for obj in groups[part]:
            obj.data.transform(Matrix.Translation(pivot)@Matrix.Rotation(-s*pi/2,4,'Y')@Matrix.Translation(-pivot))
    x=58*s
    part=side+'UpperLeg'
    box('Shorts',x,692,832,57.8,56,16,6,front=lambda a,h:(264+a,clamp(h,701,808)-440),back=lambda a,h:back(a,clamp(h,702,807)),edge=17)
    part=side+'LowerLeg'
    box('Shin',x,815,918,53,51,4,6,edge=5)
    def trim(a,h):return (264+a,clamp(h,808,843)-440)
    block('RolledDenim',x,[(806,57,56,6),(825,63,60,8),(845,57,55,6)],18,front=trim,back=lambda a,h:back(a,clamp(h,810,840)),edge=19)
    part=side+'Foot'
    box('Foot',x,894,935,54,72,4,6,-18,front=lambda a,h:(264+a,clamp(h,897,928)-440),edge=5)
    box('Sandal',x,930,945,57,77,21,4,-18,edge=12)
    for k in [-1,1]:
        tube('LeatherStrap',[(x,-91,930),(x,-93,914),(x+k*25,-92,905),(x+k*54,-84,906),(x+k*55,-39,935)],[3,4,5,5,4],12,(0,0,-1))
    for y in range(-78,58,15):box('Tread',x,943,945,49,2,12,.5,y,edge=12)
    for limb,h,r,c in [('UpperLeg',697,44,16),('LowerLeg',823,51,18),('Foot',902,30,4)]:
        part=side+limb
        rings('Joint',[[(x+u,r*cos(a),h+r*sin(a)) for a in angles] for u in (-48,48)],c)
exec(Path(__file__).with_name('pipeline.py').read_text(encoding='utf8'))
