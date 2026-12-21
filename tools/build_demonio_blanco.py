"""Blender en segundo plano. Ejecutar con -b --factory-startup -P tools/build_demonio_blanco.py"""
import bpy, bmesh, sys, random, math
import numpy as np
from math import pi,sin,cos,sqrt,atan2
from pathlib import Path
from mathutils import Vector, Matrix
out=Path(__file__).resolve().parents[1]/'art'/'Personajes'/'DemonioBlanco'
args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
assert bpy.app.background
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
sc.name='Demonio blanco  |  T'
sc.render.engine='CYCLES'
sc.cycles.samples=16
sc.cycles.max_bounces=2
sc.cycles.use_denoising=True
sc.view_settings.view_transform='Standard'
sc.render.image_settings.file_format='PNG'
sc.render.image_settings.color_mode='RGB'
sc.render.resolution_percentage=100
sc.world=bpy.data.worlds.new('Estudio de ceniza')
sc.world.use_nodes=True
bg=next(n for n in sc.world.node_tree.nodes if n.type=='BACKGROUND')
bg.inputs[0].default_value=(.29,.285,.36,1)
bg.inputs[1].default_value=.65
rng=random.Random(984)
def W(p):return Vector((p[0],p[1],488-p[2]))/47.91258
def col(n,par=None):
    c=bpy.data.collections.new(n)
    (par or sc.collection).children.link(c)
    return c
rig=col('00   |   Esqueleto y anclajes')
body=col('01   |   Cuerpo')
face=col('02   |   Rostro')
horn=col('03   |   Cuernos')
hair=col('04   |   Cabello')
wings=col('05   |   Alas')
robe=col('06   |   Túnica')
stage=col('07   |   Estudio')
def rgb(h):
    return tuple(((int(h[i:i+2],16)/255+.055)/1.055)**2.4 for i in (0,2,4))+(1,)
def mat(n,h,r=.67,metal=0,im=None,spec=.2):
    m=bpy.data.materials.new(n)
    m.use_nodes=True
    m.diffuse_color=rgb(h)
    b=next(x for x in m.node_tree.nodes if x.type=='BSDF_PRINCIPLED')
    b.inputs['Base Color'].default_value=m.diffuse_color
    b.inputs['Roughness'].default_value=r
    b.inputs['Metallic'].default_value=metal
    b.inputs['Specular IOR Level'].default_value=spec
    if im:
        t=m.node_tree.nodes.new('ShaderNodeTexImage')
        t.location=(-550,280)
        t.image=im
        t.extension='EXTEND'
        m.node_tree.links.new(t.outputs[0],b.inputs['Base Color'])
    return m
def texture(n,arr):
    h,w=arr.shape[:2]
    im=bpy.data.images.new(n,w,h,alpha=False)
    pix=np.ones((h,w,4),dtype=np.float32)
    pix[:,:,:3]=np.clip(arr[::-1]/255,0,1)
    im.pixels.foreach_set(pix.ravel())
    im.update()
    im.pack()
    return im
def stone(chest):
    # Coordenadas UV en la superficie frontal. Ramificaciones de tinta y cantos claros.
    rand=random.Random(785 if chest else 83)
    R=6
    X,Z,w,h=(-70,149,140,132) if chest else (50,157,136,94)
    v,u=np.mgrid[:h*R,:w*R].astype('f')/R
    u+=X;v+=Z
    a=(np.exp(-((v-190)/53)**2)*15+np.random.default_rng(13).normal(0,1.8,u.shape))
    if chest:
        d=np.hypot(u,v-191)
        a-=np.maximum(0,1-d/46)*61+np.clip((v-220)/47,0,1)*32
        a-=np.exp(-((v-207+abs(u)*.16)/2.3)**2)*17
    else:a-=np.abs((u-118)/7)
    img=np.array([137,134,161])+a[:,:,None]
    def line(p,q,width):
        x,y=p;dx=q[0]-x;dy=q[1]-y
        k=int((min(x,q[0])-X-3)*R);l=int((min(y,q[1])-Z-3)*R)
        sl=np.s_[max(l,0):max(0,l+int((7+abs(dy))*R)),max(k,0):max(0,k+int((7+abs(dx))*R))]
        xx=u[sl]-x;yy=v[sl]-y
        t=np.clip((xx*dx+yy*dy)/(dx*dx+dy*dy+1e-8),0,1)
        dd=np.hypot(xx-t*dx,yy-t*dy)
        img[sl]+=np.maximum(0,1-abs(dd-width-.19)*3.2)[:,:,None]*24
        mix=np.clip((width+.13-dd)*4,0,1)[:,:,None]
        img[sl]=img[sl]*(1-mix)+mix*[16,12,26]
    def vein(p,t,L,w,depth):
        for j in range(L):
            ang=t+rand.uniform(-.55,.55)
            size=rand.uniform(1.7,5.1)
            q=(p[0]+cos(ang)*size,p[1]+sin(ang)*size)
            line(p,q,w*rand.uniform(.54,1.28)*(1-.81*j/L))
            if depth and rand.random()<.19:
                vein(q,t+rand.choice([-1,1])*rand.uniform(.53,1.3),rand.randint(2,6),w*.56,depth-1)
            p=q
    if chest:
        for i in range(34):
            t=(i+rand.random()*.65)*2*pi/34
            vein((cos(t)*11,191+sin(t)*11),t,rand.choice([10,17,22,28]),rand.uniform(.46,1.16),2)
        for s in (-1,1):
            vein((s*13,197),.18 if s==1 else 3,16,1.48,1)
            vein((s*23,212),.94 if s==1 else 2.2,21,.86,1)
    else:
        for p,t in [((63,165),.92),((64,235),-1.03),((92,245),-2.32),((113,164),.61),((109,175),1.41),((165,230),-2.59),((176,235),-2),((171,187),-2.37),((139,176),1.17)]:
            vein(p,t,24,.84,2)
    return texture('Grietas • '+('Pecho' if chest else 'Brazos'),img)
def fibre(n,base,strength):
    v,u=np.mgrid[0:512,0:256]/np.array([511,255])[:,None,None]
    val=(.7-abs(2*u-1)**1.6-.54*v+.25*np.cos(5*u+2*v)+.065*np.sin(61*u+2*v)+.04*np.sin(153*u+5*v))
    return texture(n,np.array(base)+strength*val[:,:,None])
tor=mat('Pecho • mármol fracturado','9592ae',im=stone(True))
arm=mat('Brazos • fisuras','918ea4',im=stone(False))
skin=mat('Rostro • ceniza','9693ac')
hands=mat('Manos • alabastro','a09cb5')
legs=mat('Piernas • ceniza','787691')
shadow=mat('Piel • sombra','5b5974')
ink=mat('Lágrimas • tinta','090612',.86,spec=.01)
void=mat('Abismo • fondo','020106',1,spec=0)
rim=mat('Abismo • borde','211929',.8,spec=.04)
iris=mat('Ojos • plata violeta','b7a8ea',.32,.08)
white=mat('Pupila • luz','fdfaff')
steel=mat('Grilletes • hierro','242338',.38,.56)
trim=mat('Cantos • acero','484660',.33,.6)
basalt=mat('Cuernos • ónice','151322',.37,.29,spec=.25)
flint=mat('Cuernos • facetas','26243b',.41,.34)
coal=mat('Botas • suela','12111f',.67,.08)
silk=mat('Cabello • perla','d5d2eb',im=fibre('Seda blanca',[201,198,222],42))
snow=mat('Cabello • luz','e4e1f6')
lilac=mat('Cabello • lavanda','aaa6c7')
low=mat('Cabello • sombra','837fa2')
quill=mat('Alas • pluma','19182a',.66,.06,fibre('Plumaje nocturno',[24,23,39],14),.09)
slate=mat('Alas • esquisto','28263e',.55,.12,spec=.13)
night=mat('Alas • fondo','0d0c18',.79,spec=.035)
edge=mat('Alas • filo','484365',.44,.25)
cloth=mat('Túnica • terciopelo','141321',.86,0,fibre('Tejido de sombra',[21,20,34],11),.045)
fold=mat('Túnica • pliegue','232137',.73,spec=.075)
deep=mat('Túnica • forro','0c0b15',.88,spec=.025)
bones={}
def bone(n,p,q,parent=None):
    bones[n]=(p,q,parent)
    return n
root=bone('Root',(0,0,488),(0,0,435))
hip=bone('Pelvis',(0,0,275),(0,0,235),root)
spine=bone('Torso',(0,0,235),(0,0,156),hip)
neck=bone('Cuello',(0,0,156),(0,0,141),spine)
head=bone('Cabeza',(0,0,141),(0,0,65),neck)
parts=[]
def obj(n,c,data):
    o=bpy.data.objects.new(n,data)
    c.objects.link(o)
    return o
def mesh(n,c,b,V,F,m,ids=None,uv=None,orig=None,bev=0,mir=False):
    origin=W(orig or bones[b][0])
    me=bpy.data.meshes.new(n)
    me.from_pydata([W(p)-origin for p in V],[],F)
    me.update()
    for ma in m if isinstance(m,list) else [m]:me.materials.append(ma)
    if ids!=None:
        for f,i in zip(me.polygons,ids):f.material_index=i
    bm=bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bm.to_mesh(me)
    bm.free()
    o=obj(n,c,me)
    o.location=origin
    layer=me.uv_layers.new(name='UV')
    for f in me.polygons:
        a=max(range(3),key=lambda k:abs(f.normal[k]))
        for li in f.loop_indices:
            i=me.loops[li].vertex_index
            x,y,z=V[i]
            if uv: val=uv[i]
            elif m==arm and a==1:val=((abs(x)-50)/136,(251-z)/94)
            elif m==tor and a==1:val=((x+70)/140,(281-z)/132)
            else:
                s,t=[(y,-z),(x,-z),(x,y)][a]
                val=(.5+s/800,.9+t/800)
            layer.data[li].uv=val
    if mir:o.modifiers.new('Simetría X','MIRROR')
    if bev:
        be=o.modifiers.new('Chaflán','BEVEL')
        be.width=bev/48;be.segments=2;be.harden_normals=True
        o.modifiers.new('Normales ponderadas','WEIGHTED_NORMAL')
    parts.append((o,b))
    return o
def bridge(F,a,d,N):
    for i in range(N):F.append((a+i,a+(i+1)%N,d+(i+1)%N,d+i))
def loft(n,c,b,rings,m,bev=0,orig=None,mir=False,ids=None,uv=None):
    N=len(rings[0])
    F=[]
    for j in range(len(rings)-1):bridge(F,N*j,N*(j+1),N)
    k=N*(len(rings)-1)
    F.extend([tuple(range(N)),tuple(range(k,k+N))])
    return mesh(n,c,b,sum(rings,[]),F,m,ids,uv,orig,bev,mir)
def box(n,c,b,p,size,m,bev=2):
    x,y,z=p;w,d,h=[r/2 for r in size]
    return loft(n,c,b,[[(x+i*w,y+j*d,z+v*h) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]] for v in [-1,1]],m,bev)
def poly(n,c,b,pts,y,d,m,mir=False,bev=0):
    return loft(n,c,b,[[(x,y+j,z) for x,z in pts] for j in [0,d]],m,bev,mir=mir)
def sample(P,k):
    Q=[Vector(p) for p in P]
    res=[]
    for i in range(len(P)-1):
        a,b,c,d=Q[max(i-1,0)],Q[i],Q[i+1],Q[min(i+2,len(P)-1)]
        for j in range(k):
            t=j/k
            res.append(b+.5*t*((c-a)+t*((2*a-5*b+4*c-d)+t*(3*(b-c)+d-a))))
    return res+[Q[-1]]
# Secciones lenticulares con nervadura. El cuarto componente es el semiancho.
def lock(n,c,b,P,m,s=1,k=2,depth=.42,mir=False,torn=False,tilt=0,orig=None):
    if 'game' in args:k=max(1,k//2)
    path=sample(P,k)
    rings=[];ids=[];uv=[]
    profile=[(-1,0),(-.68,-.54),(-.15,-1),(.62,-.55),(1,0),(.56,.62),(-.1,.95),(-.68,.5)]
    for j,p in enumerate(path):
        x,y,z,w=p
        w=max(.23,w)
        t=j/(len(path)-1)
        q=path[min(j+1,len(path)-1)]-path[max(j-1,0)]
        normal=Vector((q.z,-q.x)).normalized()
        ring=[]
        for l,(u,v) in enumerate(profile):
            a=u*w
            if torn and l in (0,4) and j>1 and j<len(path)-1 and (j+l)%5==2:a*=.45
            ring.append((s*(x+a*normal.x),y+w*v*depth+tilt*a,min(487.9,z+a*normal.y) if c==robe and z>487.5 else z+a*normal.y))
            uv.append((.5+.49*u,1-t))
            if j<len(path)-1:
                ids.append(0 if not isinstance(m,list) else [2,0,0,1,1,0,0,2][l])
        rings.append(ring)
    return loft(n,c,b,rings,m,orig=orig or (0,*P[0][1:3]) if mir else orig or (P[0][0]*s,*P[0][1:3]),mir=mir,ids=ids,uv=uv)

def octagon(w,d,z,cut=6):
    return [(a,b,z) for a,b in [(w-cut,-d),(w,-d+cut),(w,d-cut),(w-cut,d),(-w+cut,d),(-w,d-cut),(-w,-d+cut),(-w+cut,-d)]]
loft('Abdomen',body,spine,[octagon(61,33,217),octagon(57,32,239),octagon(53,30,258)],deep,1.2)
loft('Cervical',body,neck,[octagon(23,21,133),octagon(21,21,151),octagon(37,26,169)],shadow,1)
for j in range(3):
    x=9+j*5
    lock('Cuello • fisura.%02d'%j,body,neck,[(x,-21,138,1.25),(x-2,-21.3,146,.86),(x+1,-22,151,.7),(x+1+j*3,-24,160,.3)],ink,mir=True,k=2,depth=.74)
box('Cadera',body,hip,(0,0,270),(115,63,47),deep,5)
# Perímetro rectangular, apertura circular y paredes del cráter.
def chest():
    steps=48
    loops=[[] for _ in range(8)]
    for j in range(steps):
        a=2*pi*j/steps
        x,z=cos(a),sin(a)
        r=rng.uniform(.94,1.08)
        u=abs(x);v=abs(z)
        sx=x/(u**8+v**8)**.125;sz=z/(u**8+v**8)**.125
        for i,(xx,y,zz) in enumerate([
            (sx*59,33,196+33*sz),(sx*62,29,196+36*sz),(sx*62,-29,196+36*sz),
            (sx*60,-35,196+34*sz),(x*22*r,-37,191+z*22*r),
            (x*16.6*r,-38.3,191+z*16.6*r),(x*13.6*r,-35,191+z*13.6*r),
            (x*12*r,-10,191+z*12*r)]):
            loops[i].append((xx,y,zz))
    ids=[0]*steps*5+[1]*steps+[2]*steps+[0,2]
    uv=[((x+70)/140,(281-z)/132) for ring in loops for x,y,z in ring]
    loft('Tórax • cavidad',body,spine,loops,[tor,rim,void],ids=ids,uv=uv)
chest()
for i in range(30):
    a=2*pi*i/30+.05
    def chip(r,t):return (cos(t)*r,191+sin(t)*r)
    poly('Rotura.%02d'%i,body,spine,[chip(15,a-.09),chip(rng.uniform(18,24),a),chip(15,a+.08)],-38.6,2,rim)
for s,side in [(1,'.L'),(-1,'.R')]:
    upper=bone('Brazo'+side,(s*61,0,204),(s*109,0,204),spine)
    lower=bone('Antebrazo'+side,(s*109,0,204),(s*176,0,204),upper)
    hand=bone('Mano'+side,(s*176,0,204),(s*232,0,204),lower)
    thigh=bone('Muslo'+side,(s*33,0,272),(s*33,0,370),hip)
    shin=bone('Pierna'+side,(s*33,0,370),(s*33,0,457),thigh)
    foot=bone('Pie'+side,(s*33,0,457),(s*33,-44,476),shin)
    for n,b,x,w,d,h,m,r in [
        ('Deltoides',upper,85,49,66,77,arm,5),
        ('Codo',lower,107,14,71,80,steel,2.5),
        ('Radio',lower,141,65,65,74,arm,4),
        ('Brazal',hand,177,20,72,80,steel,3.6),
        ('Puño',hand,207,47,66,71,hands,5),
        ('Tope',hand,230,8,65,69,steel,3),
        ('Junta',upper,62,7,65,73,steel,2)]:
        box(n+side,body,b,(s*x,0,204),(w,d,h),m,r)
    for j,x in enumerate([102,112,170,184]):
        box('Ribete.%d'%j+side,body,lower if j<2 else hand,(s*x,0,204),(1.4,72.6,80.6),trim,.56)
    box('Pulgar'+side,body,hand,(s*200,2,235),(25,44,13),hands,4)
    box('Muslo'+side,body,thigh,(s*34,0,320),(65,64,104),legs,4)
    box('Rodilla'+side,body,shin,(s*34,0,370),(66,65,15),steel,3)
    box('Tibia'+side,body,shin,(s*34,0,414),(64,62,85),legs,4)
    box('Tobillo'+side,body,foot,(s*34,-2,455),(65,65,12),steel,2)
    box('Empeine'+side,body,foot,(s*35,-10,466),(67,82,27),hands,4)
    box('Suela'+side,body,foot,(s*35,-10,482),(69,84,12),coal,3)
    for j in range(3):
        x=10+13*j
        pts=[(s*(x-12),218),(s*(x+10),219),(s*(x+8),238),(s*(x+4),247),(s*(x+9),277-j*9),(s*(x-5),246)]
        poly('Esquirla costal.%d'%j+side,body,spine,pts,-36.2+j*.3,5,tor)
        for v in parts[-1][0].data.vertices:
            z=488-(parts[-1][0].location.z+v.co.z)*47.91258
            v.co.y-=max(0,z-232)*.31/47.91258
# Rostro de bordes biselados. Todos los rasgos son sólidos independientes.
loft('Cráneo',face,head,[[(-w,-d,z),(w,-d,z),(w,31,z),(-w,31,z)] for w,d,z in [(26,27,66),(38.5,37.5,88),(38.5,37.5,142)]],skin,5.5)
poly('Cuenca',face,head,[(4,103),(28,96),(32,98),(30,106),(25,110),(13,109),(5,107)],-38.5,2,ink,True,.22)
poly('Ceño',face,head,[(5,103),(20,99),(28,93),(26,97),(34,94),(31,100),(21,102),(8,105)],-39.3,2,ink,True)
poly('Párpado',face,head,[(10,104),(27,100),(24,105),(17,106)],-39.4,1,shadow,True)
poly('Iris',face,head,[(13,104.2),(24,102.1),(21,104.1),(16,104.8)],-39.65,.7,iris,True)
poly('Brillo',face,head,[(17,103.6),(18,103.3),(18,104.6),(17.4,105)],-39.89,.6,white,True)
for j,p in enumerate([[(26,105),(30,104),(27,114),(28,119),(25.4,116),(24,132),(23.5,118),(24.7,113),(22,108)],[(15,107),(19,108),(18,112),(20,117),(16,112)],[(24,128),(25,125),(26,135),(24,139)],[(4,103),(2.4,100),(2.7,95),(3.6,100),(7,103)],[(29,109),(33,106),(30,114),(30,120)]]):
    poly('Tinta.%02d'%j,face,head,p,-38.06,1.5,ink,True)
poly('Boca',face,head,[(-9,128),(-5,125.6),(3,125.3),(8,126.8),(9,128.2),(3,126.6),(-5,126.8)],-38,1,ink)
mesh('Nariz',face,head,[(-1.8,-37.3,118),(1.8,-37.3,118),(0,-37.3,109),(0,-40,118.8)],[(0,1,2),(0,1,3),(1,2,3),(2,0,3)],[skin,shadow],[0,1,1,0])
# Cuernos por tramos y anillos de crecimiento tallados.
def horns():
    P=[(25,-3,77,15),(41,-1,77,19),(57,1,72,18),(67,1,62,14.8),(68,0,49,11),(65,-3,36,7.5),(59,-7,23,4.4),(51,-10,9,.25)]
    path=sample(P,3);rings=[];ids=[]
    for j,p in enumerate(path):
        x,y,z,r=p
        d=path[min(j+1,len(path)-1)]-path[max(j-1,0)]
        u=Vector((-d.z,d.x)).normalized()
        for f in ([.93,1.015] if j%3==0 and j and j<len(path)-1 else [1]):
            ring=[]
            for l in range(12):
                a=l*pi/6+.1
                w=r*f*cos(a)
                ring.append((x+u.x*w,y+r*f*sin(a),z+u.y*w))
                if len(rings):ids.append(2 if f>1 else int(l in [6,8,11] and j%5!=0))
            rings.append(ring)
            if f==.93:
                # Separación sobre la tangente para dar volumen a las estrías.
                rings[-1]=[(a-u.y*.72,b,c+u.x*.72) for a,b,c in ring]
    loft('Cornamenta • estrías',horn,head,rings,[basalt,flint,ink],orig=(0,0,77),mir=True,ids=ids)
horns()
# Melena partida y mechones de las sienes.
loft('Coronilla',hair,head,[octagon(13,15,54,4),octagon(27,25,61,11),octagon(38,31,83,13),octagon(38,30,94,12)],lilac,1)
H=[silk,snow,lilac];D=[lilac,silk,low]
for i,P in enumerate([
 [(0,-38,76,.55),(8,-38,62,4),(21,-38,72,6),(33,-40,92,7),(37,-41,122,4),(34,-42,137,.3)],
 [(1,-22,62,1),(12,-29,56,5),(26,-35,66,8),(40,-32,94,10),(47,-31,131,8),(62,-28,158,6),(87,-24,169,.28)],
 [(0,-12,58,1),(10,-17,55,5),(28,-20,63,8),(42,-22,92,7),(60,-19,108,4),(76,-17,111,.2)],
 [(30,-24,92,4),(44,-25,105,8),(54,-23,126,9),(72,-21,144,8),(99,-21,156,6),(120,-18,167,.2)],
 [(31,-9,82,4),(46,-7,97,9),(65,-6,119,9),(91,-4,128,5),(112,-3,135,4),(122,-8,148,3),(122,-9,164,.2)],
 [(32,-19,100,5),(41,-21,124,9),(49,-23,145,7),(62,-23,160,6),(83,-25,168,.2)],
 [(9,-34,67,.3),(21,-35,73,4),(29,-36,83,3),(35,-38,104,.23)],
 [(3,-6,58,1),(19,-9,59,6),(38,-8,89,9),(60,-7,113,5),(84,-5,121,.23)]
]):
    lock('Flequillo.%02d'%i,hair,head,P,H if i not in [5,6] else D,k=4,depth=.58,mir=True)

for s,side in [(1,'.L'),(-1,'.R')]:
    mane=bone('Melena'+side,(s*26,36,102),(s*73,91,241),head)
    for j in range(4):
        lock('Sien.%d'%j+side,hair,head,[(14,-8+6*j,57,3),(34,-15+7*j,69,9),(42,-24+8*j,91,8),(43,-25+9*j,113,8),(50,-22+10*j,130,9),(74,-14+10*j,156,6),(89,-10+10*j,179,.25)],H if j%2==0 else D,s,3,.88,tilt=-.22)
    for j in range(3):
        lock('Velo.%d'%j+side,hair,mane,[(22,13+j*6,69,6),(41,19+j*6,95,11),(51,20+j*8,126,16),(64,23+j*9,162,23),(85,27+j*11,232,30),(92,34+j*13,280,27),(106,35+j*13,326,19),(129,38+j*16,367-j*14,.27)],D,s,3,.7)
    for i,P in enumerate([
        [(30,12,98,6),(47,11,128,16),(77,6,164,24),(110,7,224,24),(126,8,269,19),(147,3,314,17),(165,-7,358,9),(177,-11,397,.3)],
        [(48,8,139,10),(92,7,187,21),(110,2,234,16),(132,-1,273,12),(160,-3,292,8),(170,-8,310,5),(162,-10,327,.3)],
        [(55,13,151,8),(97,19,193,15),(123,19,230,14),(146,14,250,10),(155,11,266,6),(147,10,280,.4)],
        [(54,0,152,10),(84,-3,205,18),(92,-9,248,14),(111,-16,289,15),(134,-21,324,10),(160,-22,339,6),(179,-20,334,.4)],
        [(40,22,113,7),(76,14,170,19),(79,7,231,18),(83,2,270,14),(94,-4,292,7),(101,-7,323,.25)],
        [(68,1,175,8),(101,-5,230,14),(114,-7,272,16),(132,-12,315,15),(154,-18,351,11),(163,-24,389,.3)]
    ]):
        lock('Cascada.%02d'%i+side,hair,mane,P,H if i in (1,3,5) else D,s,3,.6,tilt=.18)
    for i,P in enumerate([
        [(1,7,56,2),(14,23,59,9),(31,39,89,17),(41,65,143,23),(69,86,190,29),(95,94,240,20),(85,103,292,15),(95,109,329,8),(112,112,345,.3)],
        [(3,14,57,2),(20,32,66,10),(41,45,97,14),(65,67,138,16),(92,82,154,12),(114,85,174,6),(119,87,195,.3)],
        [(12,36,76,4),(32,56,122,16),(69,84,176,21),(97,96,202,12),(107,98,226,6),(116,96,233,.3)],
        [(8,19,58,3),(30,30,80,9),(45,43,108,12),(61,57,132,6),(85,60,138,.3)],
        [(26,61,112,10),(45,86,171,27),(65,103,223,26),(72,111,275,19),(61,119,326,16),(67,120,369,10),(94,117,395,.3)],
        [(32,74,147,8),(54,99,205,18),(88,109,247,16),(113,112,272,9),(127,113,298,4),(121,112,322,.3)],
        [(6,19,56,1),(14,45,84,13),(18,77,138,25),(25,101,196,33),(43,116,255,27),(40,123,312,21),(26,128,361,15),(44,127,403,.32)],
        [(10,50,92,3),(21,85,159,15),(44,107,219,22),(67,119,254,16),(82,120,287,9),(78,122,310,.22)],
        [(16,83,143,7),(30,106,195,20),(40,123,245,17),(55,129,292,15),(51,131,327,9),(36,131,355,.3)],
        [(6,31,61,1),(12,55,92,11),(10,86,148,15),(16,109,206,19),(13,125,257,17),(22,135,296,11),(19,137,339,.3)],
        [(22,91,171,6),(47,113,220,18),(70,121,239,13),(93,122,242,6),(108,120,235,.2)],
        [(36,79,163,4),(71,100,213,16),(96,109,246,12),(109,111,277,6),(129,113,287,.3)]
    ]):
        lock('Espalda.%02d'%i+side,hair,mane,P,H if i not in (0,4,5,8) else D,s,3,.57,tilt=-.24)
lock('Melena • central',hair,head,[(0,16,56,4),(-2,59,102,13),(0,93,169,20),(-2,116,227,24),(1,133,292,20),(-6,139,340,18),(3,141,385,12),(0,136,417,.25)],H,k=4,depth=.58)
# Alas, capas de remeras con puntas rasgadas y pliegue central.
for s,side in [(1,'.L'),(-1,'.R')]:
    c=col('Ala'+side,wings)
    scap=bone('Ala'+side,(s*45,28,176),(s*176,59,88),spine)
    tip=bone('Vuelo'+side,(s*176,59,88),(s*294,85,41),scap)
    lock('Arco'+side,c,scap,[(34,26,181,18),(88,42,154,33),(143,53,121,35),(191,63,76,30),(234,71,53,23),(276,79,37,12),(312,85,24,.4)],[quill,slate,night],s,3,.66)
    # x inicial, altura inicial, curvatura, extremo, grosor
    for layer,rows in enumerate([
        [(64,161,26,173,370,36),(92,151,35,197,397,34),(114,147,32,214,434,32),(138,135,33,241,443,35),(162,138,38,269,430,36),(183,122,30,292,456,37),(196,120,27,302,394,34),(209,97,18,326,357,29),(219,86,17,298,313,26),(216,74,17,321,296,31),(222,60,17,299,230,25),(225,47,15,317,215,29),(234,43,13,285,121,20)],
        [(59,162,24,146,310,32),(86,148,15,173,351,30),(101,142,26,194,342,28),(125,133,15,216,384,29),(142,117,18,243,367,31),(168,112,18,271,398,29),(182,108,25,292,361,28),(193,90,28,301,307,29),(196,83,12,275,265,29),(202,79,23,312,246,25),(205,65,16,292,194,26),(216,58,15,307,182,19)],
        [(63,154,20,147,270,27),(88,144,24,169,293,27),(109,135,22,204,303,25),(128,125,19,216,264,28),(150,103,10,242,297,26),(164,103,11,263,260,25),(178,96,10,281,234,21),(189,76,10,255,184,21),(207,58,8,285,145,18),(221,49,11,268,122,18)]
    ]):
        for j,(x,z,bend,xx,zz,w) in enumerate(rows):
            P=[]
            for t,size in [(0,.4),(.27,.91),(.52,.89),(.77,.51),(.91,.2),(1,.009)]:
                a=x+(xx-x)*t-bend*sin(2*pi*t)*(.44 if layer else .55)
                y=49+.17*(a-60)+.19*(z+(zz-z)*t-130)+12*sin(t*pi)-layer*15
                P.append((a,y,z+(zz-z)*t,w*size))
            palette=[[night,quill,night],[quill,slate,night],[slate,quill,night]][(j+layer)%3]
            b=tip if x>=178 else scap
            lock('Remera.%d.%02d'%(layer,j)+side,c,b,P,palette,s,2,.32,torn=True,tilt=.12)
            if layer==1 or (layer==0 and j>3):
                a,y,v,r=P[2]
                f,g,h,_=P[4]
                lock('Barba.%d.%02d'%(layer,j)+side,c,b,[(a+r*.42,y,v,7),((a+f)/2+r*.61,(y+g)/2,(v+h)/2,8),(f+10,g,h-6,.24)],[quill,slate,night],s,2,.39)
    for j in range(9):
        x=78+18*j
        z=160-(x-74)*.72
        P=[(x,51+.16*(x-74),z,6),(x+12,69+.16*(x-74),z+18,20),(x+36,86+.16*(x-74),z+59,21),(x+56,92+.16*(x-74),z+97,12),(x+65,95+.16*(x-74),z+136+(j%3)*9,.3)]
        lock('Dorso.%02d'%j+side,c,tip if x>=178 else scap,P,[quill,slate,night] if j%2 else [night,quill,night],s,2,.38,torn=True)
    for j,(x,z,xx,zz,w) in enumerate([(182,274,206,409,10),(211,278,240,425,11),(239,302,268,433,12),(250,324,293,457,11),(275,270,318,384,10),(276,240,316,340,10),(253,193,322,289,11),(268,160,310,226,8),(224,97,316,213,9),(215,59,286,133,8)]):
        y=92+(z-180)*.18
        lock('Aguja.%02d'%j+side,c,tip,[(x,y,z,6),(x+(xx-x)*.45,y+7,z+(zz-z)*.33,w),(xx-4,y+16,zz-31,w*.8),(xx,y+24,zz,.27)],[slate,quill,night],s,3,.41,torn=True)
    for i,P in enumerate([
        [(67,30,151,10),(113,34,128,16),(142,37,104,11),(168,42,75,.3)],
        [(94,33,137,8),(136,37,110,15),(155,38,82,11),(194,47,49,.25)],
        [(126,39,117,8),(165,43,82,17),(196,47,61,12),(228,52,38,.3)],
        [(160,45,86,7),(195,49,56,14),(231,55,41,10),(278,62,27,.3)],
        [(195,52,56,6),(233,58,39,13),(275,62,28,8),(308,65,24,.3)],
        [(231,56,42,6),(259,60,42,12),(278,64,55,8),(300,64,58,.25)],
        [(203,47,55,5),(230,50,64,15),(253,53,90,10),(270,55,106,.3)],
        [(145,34,110,6),(162,36,117,13),(182,41,136,6),(199,44,154,.22)],
        [(168,38,84,9),(187,39,97,16),(204,44,123,8),(217,47,142,.3)]
    ]):
        lock('Cobertera.%02d'%i+side,c,tip if i in [3,4,5,6] else scap,P,[slate,quill,night],s,3,.42,torn=True)

# Túnica abierta en paños articulados.
loft('Faja',robe,hip,[octagon(56,34,244),octagon(61,37,259),octagon(68,38,283)],deep,1)
loft('Cinturón',robe,hip,[octagon(61,36,252),octagon(63,38,265)],steel,1.2)
for s,side in [(1,'.L'),(-1,'.R')]:
    skirt=bone('Faldón'+side,(s*45,0,260),(s*137,0,432),hip)
    b='Muslo'+side
    for back in [False,True]:
        for j,(x,xx,z,w,curve) in enumerate([(13,12,479,23,1),(25,50,458,27,3),(38,78,472,26,10),(48,102,487,28,6),(51,137,481,29,6),(54,176,487,28,10),(55,207,486,26,11),(56,228,487,24,13),(56,198,444,27,16),(54,163,396,24,14),(50,141,373,23,13),(49,113,326,15,14),(22,88,396,21,12),(16,48,356,15,6),(37,141,435,23,13)]):
            P=[]
            for t,d in [(0,.28),(.24,.73),(.52,1),(.72,.78),(.9,.27),(1,.009)]:
                a=x+(xx-x)*t**1.36-curve*sin(pi*t)
                y=(40+sin(t*pi)*13+t*12-max(0,a-70)*.29+(.7*j if j<8 else 12)+rng.uniform(-2,2))*(1 if back else -1)
                P.append((a,y,253+(z-253)*t,w*d))
            palette=[[deep,cloth,deep],[cloth,fold,deep],[fold,cloth,deep]][j%3 if j%3!=2 or j>=8 else 1]
            lock(('Cola' if back else 'Paño')+'.%02d'%j+side,robe,b if j<3 else skirt,P,palette,s,2,.47,torn=True,tilt=(-1 if back else 1)*.14)
    for j in range(6):
        y=(j-2.5)*18
        lock('Forro.%02d'%j+side,robe,skirt,[(50,y*.62,258,12),(69,y*.88,317,22),(89,y,378,23),(111,y*1.11,439,24),(131+6*(j%2),y*1.26,481-5*(j%3),.33)],[deep,cloth,deep],s,3,.86,torn=True)
    for i in range(5):
        lock('Costado.%02d'%i+side,robe,skirt,[(54,0,262,10),(76,0,332,25),(106+i*11,0,415,34),(135+i*18,0,483-i%2*16,.2)],[cloth,fold,deep],s,3,1.15,torn=True)
lock('Lengüeta',robe,hip,[(0,-39,249,7),(0,-48,275,12),(-2,-60,324,13),(0,-65,415,9),(0,-66,474,.25)],[deep,cloth,deep],depth=.55)
# Esqueleto. Influencia rígida de 1.0 por pieza, conservando los orígenes.
ar=bpy.data.armatures.new('Demonio • FK')
ob=obj('DemonioBlanco',rig,ar)
bpy.context.view_layer.objects.active=ob
ob.select_set(True)
bpy.ops.object.mode_set(mode='EDIT')
for n,(a,b,par) in bones.items():
    e=ar.edit_bones.new(n)
    e.head=W(a);e.tail=W(b)
    if par:e.parent=ar.edit_bones[par]
bpy.ops.object.mode_set(mode='OBJECT')
ar.display_type='STICK'
ob.show_in_front=True
ob.select_set(False)
for o,b in parts:
    o.parent=ob
    g=o.vertex_groups.new(name=b)
    g.add(list(range(len(o.data.vertices))),1,'REPLACE')
    mod=o.modifiers.new('Rig • FK','ARMATURE')
    mod.object=ob
for n,p,b in [('Abismo',(0,-41,191),spine),('Palma.L',(210,-36,205),'Mano.L'),('Palma.R',(-210,-36,205),'Mano.R')]:
    a=obj('FX.'+n,rig,None)
    a.empty_display_size=.15
    a.parent=ob;a.parent_type='BONE';a.parent_bone=b
    a.matrix_parent_inverse=(ob.matrix_world @ ob.pose.bones[b].matrix @ Matrix.Translation((0,ar.bones[b].length,0))).inverted()
    a.location=W(p)
def aim(o,p,target):
    o.location=Vector(p)
    o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()
def light(n,p,power,size,color):
    d=bpy.data.lights.new(n,'AREA')
    o=obj(n,stage,d)
    d.energy=power;d.shape='DISK';d.size=size;d.color=color
    aim(o,p,(0,0,5))
light('Luz • perla',(-5,-8,14),1070,7,(1,.95,1))
light('Luz • relleno',(6,-7,7),520,6,(.81,.83,1))
light('Luz • recorte',(-5,5,12),640,4,(.72,.68,1))
light('Luz • cenital',(6,4,14),490,4,(.98,.91,1))
light('Luz • nuca',(0,11,7),430,7,(.91,.89,1))
def camera(n,p,scale,target=(0,0,5)):
    d=bpy.data.cameras.new(n)
    d.type='ORTHO';d.ortho_scale=scale
    o=obj(n,stage,d);aim(o,p,target)
    return o
cams=[camera('Frente',(0,-30,5),15.2),camera('Tres cuartos',(14,-28,9.5),15.2,(.76,0,5.13)),
      camera('Espalda',(0,30,5),15.2),camera('Perfil',(30,1,5),12.2,(0,1,5)),
      camera('Rostro',(0,-20,7.75),4.2,(0,0,7.75)),camera('Isométrica',(21,-21,34),19.6,(0,1,5))]
# Fondo independiente de la iluminación del modelo.
nt=sc.world.node_tree
mix=nt.nodes.new('ShaderNodeMixShader')
lp=nt.nodes.new('ShaderNodeLightPath')
back=nt.nodes.new('ShaderNodeBackground')
back.inputs[0].default_value=(.052,.052,.07,1)
nt.links.new(lp.outputs[0],mix.inputs[0])
nt.links.new(bg.outputs[0],mix.inputs[1])
nt.links.new(back.outputs[0],mix.inputs[2])
nt.links.new(mix.outputs[0],next(n for n in nt.nodes if n.type=='OUTPUT_WORLD').inputs[0])
sc.camera=cams[0]
sc.render.resolution_x=1600;sc.render.resolution_y=1240
sc.render.filepath='//Renders/Demonio_'
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        sp=area.spaces.active
        sp.overlay.show_overlays=False
        rv=sp.region_3d
        rv.view_perspective='ORTHO'
        rv.view_location=Vector((.15,0,5.1))
        rv.view_rotation=Vector((-.09,1,-.045)).to_track_quat('-Z','Y')
        rv.view_distance=14.6
        sp.lens=50
        sp.shading.type='SOLID'
        sp.shading.color_type='TEXTURE'
        sp.shading.light='STUDIO'
        sp.shading.studio_light='paint.sl'
        sp.shading.show_specular_highlight=False
        sp.shading.background_type='VIEWPORT'
        sp.shading.background_color=(.044,.044,.061)
bpy.context.view_layer.update()
print('Piezas',len(parts),'huesos',len(bones),flush=True)
bpy.context.preferences.filepaths.save_version=0
if 'check' in args:
    graph=bpy.context.evaluated_depsgraph_get()
    assert all(sc.ray_cast(graph,W((x,-100,z)),Vector((0,1,0)))[4].name!='Cráneo' for x in [32,33,34] for z in (70,72,74,76))
    print('FX',[(a.name,tuple(round(v,3) for v in a.matrix_world.translation)) for a in rig.objects if a.type=='EMPTY'])
    issues=[];tris=0;mx=-100;mn=100
    for o,b in parts:
        ev=o.evaluated_get(graph)
        bm=bmesh.new()
        bm.from_mesh(ev.data)
        tris+=sum(len(f.verts)-2 for f in bm.faces)
        if any(not e.is_manifold or not e.is_contiguous for e in bm.edges) or any(f.calc_area()<1e-11 for f in bm.faces):
            issues.append(o.name)
        bm.free()
        for p in ev.bound_box:
            z=(ev.matrix_world @ Vector(p)).z
            mn=min(mn,z);mx=max(mx,z)
    print('Mallas a revisar',issues,'triangulos',tris,'rango',mn,mx)
if 'game' in args:
    assert 'final' not in args
    # Reducir anillos en el perfil y agrupar por zona sin perder los pesos.
    groups={}
    for o,b in parts:
        name=o.users_collection[0].name.split('|')[-1].strip()
        if name in ('Cabello','Túnica'):name+=('.R' if b.endswith('.R') else '.L' if b.endswith('.L') else '.C')
        groups.setdefault(name,[]).append(o)
    graph=bpy.context.evaluated_depsgraph_get()
    converted=[]
    for name,items in groups.items():
        batches=[[]];count=0
        for o in items:
            ev=o.evaluated_get(graph)
            me=bpy.data.meshes.new_from_object(ev,preserve_all_data_layers=True,depsgraph=graph)
            converted.append((o,me))
            tris=sum(len(p.vertices)-2 for p in me.polygons)
            if count+tris>8600:
                batches.append([]);count=0
            count+=tris
            batches[-1].append(o)
        groups[name]=batches
    for o,me in converted:
        o.modifiers.clear()
        o.data=me
    merged=[]
    for name,batches in groups.items():
        for j,batch in enumerate(batches):
            bpy.ops.object.select_all(action='DESELECT')
            for o in batch:o.select_set(True)
            o=batch[0]
            bpy.context.view_layer.objects.active=o
            if len(batch)>1:bpy.ops.object.join()
            o.name='DB_'+name+'_%02d'%j
            o.modifiers.new('Rig','ARMATURE').object=ob
            assert all(len(v.groups)==1 for v in o.data.vertices),name
            merged.append(o)
    bpy.ops.object.select_all(action='DESELECT')
    for o in merged+[ob]:o.select_set(True)
    bpy.context.view_layer.objects.active=ob
    bpy.ops.export_scene.gltf(filepath=str(out/'DemonioBlanco.glb'),export_format='GLB',use_selection=True,export_animations=False,export_skins=True,export_yup=True)
    print('GLB • grupos',len(merged))
if 'final' in args:
    sc['Escala']='10 unidades de altura hasta los cuernos. 1 unidad = 1 stud de diseño.'
    sc['Uso']='Alt + Z para rayos X. Alt + Mayús + Z para superposiciones. Seleccionar DemonioBlanco y entrar en modo Pose para animar.'
    sc['Frente']='-Y • Eje vertical Z'
    bpy.ops.wm.save_as_mainfile(filepath=str(out/'DemonioBlanco.blend'),compress=True)
else: sc.cycles.samples=3
for i in range(6):
    if str(i) not in args:continue
    sc.camera=cams[i]
    width=1600 if 'final' in args else 960
    sc.render.resolution_x=width if i!=3 else round(width*.59)
    sc.render.resolution_y=round(width*.775)
    sc.render.filepath=str(out/(cams[i].name+'.png'))
    bpy.ops.render.render(write_still=True)
