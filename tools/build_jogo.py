"""Rebuild Jogo from the project root with Blender 5.3 -b --factory-startup -P tools/build_jogo.py -- final."""
import sys, math, random
from pathlib import Path
import bpy, bmesh
from mathutils import Vector
from math import sin, cos, pi, sqrt, radians, atan2
import numpy as np

assert bpy.app.background
args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
final='final' in args
out=Path(__file__).resolve().parents[1]/'art'/'Personajes'/'Jogo'
out.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
sc=bpy.context.scene
sc.name='Jogo'
S=45
def W(p):return Vector(p)/S
def rgb(h):return np.array(list(bytes.fromhex(h)),np.float32)
def lin(c):
    c=c/255.
    return np.where(c<.04045,c/12.92,((c+.055)/1.055)**2.4)
def collection(n):
    c=bpy.data.collections.new(n);sc.collection.children.link(c);return c
rig,body,arms,legs,head,eyes,ears,fur,cloth,staff,studio=[collection('%02d | '%i+n) for i,n in enumerate(
    ['Esqueleto','Túnica','Brazos','Piernas','Volcán','Rostro','Cilindros','Cuello','Capa','Bastón','Estudio'])]
# The texture is built in pattern space. No reference image or external maps are required.
N=2048
atlas=np.zeros((N,N,3),dtype=np.float32)+rgb('594134')
rng=np.random.default_rng(238)
def rect(i,j,w,h,x0,x1,z0,z1):
    global X,Z,tile
    tile=atlas[j:j+h,i:i+w]
    Z,X=np.mgrid[0:h,0:w].astype('f')
    Z=z0+(Z+.5)*(z1-z0)/h;X=x0+(X+.5)*(x1-x0)/w
def fill(h,a=1):
    tile[:]+=(rgb(h)-tile)*(a[...,None] if isinstance(a,np.ndarray) else a)
def grain(k):tile[:]+=rng.normal(0,k,X.shape)[...,None]
def sat(x):return x.clip(0,1)
def stroke(points,col,width=1,alpha=1):
    for (x,z,r),(x1,z1,r1) in zip(points,points[1:]):
        pad=max(r,r1)*width+1
        sl=(slice(np.searchsorted(Z[:,0],min(z,z1)-pad),np.searchsorted(Z[:,0],max(z,z1)+pad)),
            slice(np.searchsorted(X[0],min(x,x1)-pad),np.searchsorted(X[0],max(x,x1)+pad)))
        dx,dz=x1-x,z1-z
        t=sat(((X[sl]-x)*dx+(Z[sl]-z)*dz)/max(.0001,dx*dx+dz*dz))
        d=np.hypot(X[sl]-x-t*dx,Z[sl]-z-t*dz)
        tile[sl]+=(rgb(col)-tile[sl])*sat((width*(r+t*(r1-r))-d)*3+.5)[...,None]*alpha
def blossom(x,z,r,angle,n=5):
    u,v=X-x,Z-z
    a=np.arctan2(v,u)-angle
    d=np.hypot(u,v)
    # round overlapping petals on a subtly uneven ink edge
    b=(a+pi/n)%(2*pi/n)-pi/n
    p=.58 if n==4 else .619
    e=(p*np.cos(b)+np.sqrt((1-p)**2-(p*np.sin(b))**2))*(1+.032*np.cos(a*3+.5)+.015*np.sin(11*a))
    fill('121119',sat((r*e-d)*2.3+.45))
def textile(front,flowers):
    fill('9b9e5a' if front else '979b59')
    if not front:fill('605f38',.48*sat((Z-154)/155))
    for x,z,r,a in flowers:
        blossom(x,z,r,a,4 if r<14 else 5)
        if x:blossom(-x,z,r,pi-a,4 if r<14 else 5)
    tile[:]*=(1+.018*np.sin(X*.31+Z*.07)+.014*np.cos(Z*.36-X*.21)+.018*np.sin(X*4)*np.sin(Z*5))[...,None]
    grain(2.5)
rect(0,0,1024,1024,-205,205,0,410)
textile(False,[(0,262,22,.2),(54,303,21,.5),(107,284,15,.3),(151,305,13,.3),
(82,226,27,.5),(135,239,16,.9),(39,188,24,.1),(0,119,17,.3),(100,150,22,.8),(145,177,21,.1),
(73,97,13,.1),(130,96,24,.55),(175,93,15,.38),(179,208,14,.17),(33,85,12,.7)])
rect(0,1024,1024,512,-205,205,175,380)
textile(True,[(102,311,16,.15),(59,270,18,.44),(23,299,12,.62),(131,278,18,.1),(135,342,12,.1),(67,329,14,.04),(16,253,10,.73)])
rect(0,1536,1024,512,-180,180,350,465)
U=X+1.85*np.sin(Z*.19+np.sin(X*.31))+.48*np.sin(Z*.61+X*.12)
fill('886451')
fill('b79374',.6*sat((Z-381)/73))
fill('492e2b',.62*sat((406-Z)/36))
tile[:]+=(7*np.sin(U*.56)+4*np.cos(U*1.4)+3*np.sin(U*2.2)+1.6*np.sin(U*6))[...,None]
rand=random.Random(16)
for i in range(-18,18):
    x=i*10+rand.uniform(-2,2)
    z=rand.uniform(395,444)
    pts=[(x,460,1),(x+.8,441,1.2),(x-1,429,.55),(x+2,418,1.4),(x,411,1.15),(x-2,406,.47),(x+.1,397,1),(x+2,386,.64),(x,369,0)]
    pts=[(a+rand.uniform(-1,1),b+rand.uniform(-3,3),w*rand.uniform(.6,1.3)) for a,b,w in pts]
    j=rand.randint(0,4);pts=pts[j:j+rand.randint(4,9)]
    pts[-1]=(*pts[-1][:2],0)
    if j:pts[0]=(*pts[0][:2],0)
    stroke(pts,'422323',2.6,.38)
    stroke([(a+1.2,b,w) for a,b,w in pts],'eeb585',.65,.8)
    stroke(pts,'281a1c',1.12)
    a,b,w=pts[1]
    stroke([(a,b,.75),(a-3,b-5,.44),(a-2,b-10,.34),(a-5,b-15,0)],'332020')
    for j in range(6):
        a=x+rand.uniform(-5,5);b=rand.uniform(377,453)
        stroke([(a,b,0),(a-.63,b-4,rand.uniform(.1,.65)),(a+1,b-9,0)],rand.choice(['ffd9a4','321c1d']),1,.65)
grain(3.7)
rect(1024,0,512,512,-64,64,320,448)
fill('cfbcb4')
fill('79605c',sat((abs(X)-16)/35)*.85+sat((Z-366)/31)*.37)
fill('87655c',sat((348-Z)/22)*.55)
u=abs(X)
d=np.sqrt((X/26)**2+((Z-374)/18)**2)
fill('83665f',sat((1.26-d)*3)*sat((385-Z)/12))
for s in [-1,1]:
    for path in [[(1,355,0),(10,356,.4),(19,361,.6),(26,369,0)],[(6,351,0),(14,355,.44),(18,358,0)],
        [(19,354,0),(23,359,.5),(23,356,.36),(28,363,0)],[(30,368,0),(33,360,.7),(32,356,.5),(36,349,0)],
        [(38,377,.6),(36,371,1),(38,367,.6),(35,362,0)],[(12,336,0),(17,340,.43),(19,345,0)],
        [(21,339,0),(28,347,.7),(30,354,0)],[(29,373,.75),(34,376,0)]]:
        stroke([(s*x,z,w) for x,z,w in path],'483030')
    for i in range(23):
        x=rand.uniform(13,37);z=rand.uniform(340,366)
        stroke([(s*x,z,0),(s*(x+.7),z+2,.33),(s*(x+1.5),z+4,0)],'533737',.8,.56)
stroke([(-6,337,0),(-1,337,.8),(4,337,.12)],'70504a')
grain(2.8)
# End grain and dark knot of the wooden staff.
rect(1536,0,512,512,-1,1,-1,1)
r=np.hypot(X,Z);a=np.arctan2(Z,X)
fill('774b36')
tile[:]+=(9*np.sin(46*r+2*np.sin(3*a)+np.cos(a*7))+3*np.sin(r*162+np.cos(6*a)))[...,None]
fill('271b1c',sat((r-.70)*4)*.8)
grain(3)
parts=[]
materials={}
def mat(h):
    if h in materials:return materials[h]
    m=bpy.data.materials.new(h if h=='Jogo' else 'Tinte '+h)
    m.use_nodes=True
    bs=m.node_tree.nodes.get('Principled BSDF')
    bs.inputs['Roughness'].default_value=.82
    bs.inputs['Specular IOR Level'].default_value=.15
    if h!='Jogo':
        col=tuple(lin(rgb(h)))+(1,)
        m.diffuse_color=col
        bs.inputs[0].default_value=col
    materials[h]=m
    return m
ink='16131b';seam='100e16';coal='292631';shade='201e27';edge='393540'
def make(name,col,bone,verts,faces,colors,uv=None,smooth=False):
    m=bpy.data.meshes.new(name)
    m.from_pydata([W(p) for p in verts],[],faces)
    o=bpy.data.objects.new(name,m);col.objects.link(o)
    cs=[colors]*len(faces) if isinstance(colors,str) else colors
    assert len(faces)==len(cs)
    palette=list(dict.fromkeys(cs))
    for h in palette:m.materials.append(mat(h))
    layer=m.uv_layers.new(name='UVMap') if uv else None
    for f,c in zip(m.polygons,cs):
        f.material_index=palette.index(c);f.use_smooth=smooth
        if uv:
            for l in f.loop_indices:
                idx=m.loops[l].vertex_index
                p=uv(idx,f.index)
                layer.data[l].uv=(p[0]/N,p[1]/N)
    bm=bmesh.new();bm.from_mesh(m)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bm.to_mesh(m);bm.free();m.update()
    parts.append((o,bone))
    return o
def lathe(n,c,b,rows,cs,uv=None,smooth=False,caps=None):
    k=len(rows[0]);v=sum(rows,[]);f=[];colors=[]
    for j in range(len(rows)-1):
        for i in range(k):
            a=j*k+i;d=j*k+(i+1)%k
            f.append((a,d,d+k,a+k))
            colors.append(cs(j,i) if callable(cs) else cs[j] if type(cs)==list else cs)
    f.extend([list(reversed(range(k))),list(range(len(v)-k,len(v)))])
    colors.extend(caps or [colors[0],colors[-1]])
    return make(n,c,b,v,f,colors,uv,smooth)
def ring(name,c,b,prof,cs,count=20,pos=(0,0,0),axis='z',s=1,smooth=False,caps=None):
    def pt(u,v,z):
        x,y,h=pos
        return (x+s*z,y+u,h+v) if axis=='x' else (x+u,y-s*z,h+v) if axis=='y' else (x+u,y+v,h+z)
    return lathe(name,c,b,[[pt(r*cos(i*2*pi/count),r*sin(i*2*pi/count),z) for i in range(count)] for z,r in prof],cs,smooth=smooth,caps=caps)
def box(n,c,b,p,d,h,bevel=3):
    x,y,z=p;a,w,k=[v/2 for v in d]
    o=lathe(n,c,b,[[(x+i*a,y+j*w,z+l*k) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]] for l in (-1,1)],h)
    if bevel:
        mod=o.modifiers.new('Bisel','BEVEL');mod.width=bevel/S;mod.segments=1;mod.harden_normals=True
        o.modifiers.new('Normales','WEIGHTED_NORMAL')
    return o
def tube(n,c,b,path,colors,k=7,normal=(0,-1,0),smooth=False):
    vs=[Vector(p[:3]) for p in path];rows=[]
    for i,p in enumerate(vs):
        t=(vs[min(i+1,len(vs)-1)]-vs[max(i-1,0)]).normalized()
        x=t.cross(Vector(normal)).normalized();y=t.cross(x).normalized()
        w=path[i][3];d=path[i][4] if len(path[i])>4 else w
        rows.append([p+x*(cos(j*2*pi/k)*w)+y*(sin(j*2*pi/k)*d) for j in range(k)])
    return lathe(n,c,b,rows,colors,smooth=smooth)


# Tailored blocks with clipped corners. Dimensions are in 45ths of a stud.
def jacket(n,c,b,profile,h,cx=0,cy=0,cut=5):
    def loop(z,a,d):
        t=cut
        return [(cx+x,cy+y,z) for x,y in [(-a+t,-d),(a-t,-d),(a,-d+t),(a,d-t),(a-t,d),(-a+t,d),(-a,d-t),(-a,-d+t)]]
    return lathe(n,c,b,[loop(*row) for row in profile],h)
T='Torso';H='Cabeza';P='Pelvis'
jacket('Chaqueta',body,T,[(194,81,41),(198,86,46),(215,86,46),(274,91,48),(310,88,45),(320,76,39)],
       [ink,shade,coal,coal,edge])
jacket('Faja',body,P,[(172,76,38),(176,81,43),(184,81,44),(195,80,43),(200,78,42)],[ink,coal,shade,ink])
jacket('Cadera',body,P,[(153,76,37),(160,79,41),(177,79,41)],shade)
ring('Cuello alto',body,T,[(285,47),(307,49),(311,51),(325,47),(336,37),(343,36)],
    [shade,ink,coal,shade,ink],24,(0,-7,0))
box('Cruce',body,T,(0,-46,250),(7,5,103),ink,1.1)
box('Canto',body,T,(2,-48.7,250),(1.5,1,99),edge,.38)
box('Lazo',body,P,(0,-43.5,187),(7,4,24),ink,1)
for s in [-1,1]:
    suffix='.L' if s>0 else '.R'
    A='Brazo'+suffix;F='Antebrazo'+suffix;M='Mano'+suffix
    L='Muslo'+suffix;K='Pierna'+suffix;B='Pie'+suffix
    box('Manga'+suffix,arms,A,(s*117,0,285),(68,86,86),coal,5)
    box('Bocamanga'+suffix,arms,F,(s*161,0,285),(40,86,86),coal,4)
    box('Ribete'+suffix,arms,F,(s*173,0,285),(19,92,92),ink,2.7)
    box('Puño'+suffix,arms,F,(s*174,0,285),(14,93,93),shade,2.2)
    box('Mano'+suffix,arms,M,(s*197,0,285),(39,78,78),'bda49a',4)
    for q in (1,-1):
        tube('Marca'+suffix,arms,M,[(s*(197+q*4),-39,259+q*6,.06),(s*(201+q*4),-39.05,260+q*6,.6),(s*(205+q*4),-39,263+q*6,.05)],'846760',5)
    x=45*s
    jacket('Pantalón'+suffix,legs,L,[(78,41,44),(82,44,47),(100,44,47),(166,41,43),(176,38,40)],
        [ink,shade,coal,shade],x)
    jacket('Polaina'+suffix,legs,K,[(30,41,41),(35,43,44),(59,43,45),(64,42,43),(77,42,43),(84,40,42)],
        [ink,coal,ink,shade,ink],x)
    jacket('Bota'+suffix,legs,B,[(4,45,51),(8,46,53),(26,45,50),(33,42,45),(37,40,42)],
        [ink,shade,coal,ink],x+s*2,-8,6)
    box('Suela'+suffix,legs,B,(x+s*2,-9,4),(93,110,8),seam,2)
    tube('Pliegue'+suffix,legs,L,[(s*78,-45.5,91,.15),(s*71,-45.45,117,1.7),(s*70,-44,137,.9),(s*60,-43.6,158,.1)],shade,4)
    tube('Pinza'+suffix,body,T,[(s*57,-46.2,200,.1),(s*64,-46.8,214,1.6),(s*75,-47.2,234,.1)],shade,4)
# The lower face is a faceted oval with a clipped chin.
k=40
angles=[2*pi*i/k-pi for i in range(k)]
profile=[(326,10,17,-21),(332,20,26,-17),(344,34,35,-12),(360,43,42,-9),(376,46,46,-7),(388,46,45,-6),(401,41,40,-6)]
rows=[[(a*sin(t),cy-d*cos(t),z) for t in angles] for z,a,d,cy in profile]
fv=sum(rows,[])
lathe('Máscara de ceniza',head,H,rows,'Jogo',lambda i,f:(1280+fv[i][0]*4,(fv[i][2]-320)*4))
# Split crown and a recessed, blackened vent
def bark(i):
    i=abs(i-k//2)
    return (.8*cos(i*pi)+.48*cos(i*2.3),1.55*sin(i*1.81)+cos(i*3.7),[0,2,-2,1,0,-3,-1,1,2,-1,1,0,-2,1,-3,1,0,2,-1,1,-2][i])
ridges=[]
for i,t in enumerate(angles):
    a,b,d=bark(i)
    front=abs(t)
    bottom=381-12*min(1,(front/.96)**2)+min(1,front/.65)*(d*1.45-3)+2*cos(t*12)
    if front<.56:bottom=380+.7*cos(t*7)
    rim=448+d
    profile=[(bottom+4,43,-7,0),(bottom,47.7,-7,1.1),(bottom+4,49,-7,1.3),(393+b,48,-6,1.8),
             (406+d,43,-5,2.4),(421+b,36,-4,1.65),(rim-4,34,-4,1.35),(rim,32.7,-4,1),
             (rim-.8,26,-4,.55),(rim-5,23,-4,.82),(429+b,20,-4,.4),(425,14,-4,.2)]
    ridges.append([((r+j*a)*sin(t),cy-(r+j*a)*cos(t),z) for z,r,cy,j in profile])
rows=[list(l) for l in zip(*ridges)]
bv=sum(rows,[])
def barkuv(i,f):
    a=i%k
    if a==0 and f%k==k-1:a=k
    return (a/k*1022+1,1536+(bv[i][2]-350)*512/115)
lathe('Corteza y cráter',head,H,rows,lambda j,i: ['3b2423','Jogo','Jogo','Jogo','Jogo','Jogo','Jogo',
    ['ad7855','bd8660','966346'][int(abs(i-19.5))%3],'563229','321f20','23171b'][j],barkuv,caps=['241920','1d141a'])
# Low-relief eye with a separate pupil, a sweeping lower rim and a hooded lid.
def eye_patch(name,xr,zr,z0,offset,h,half=False,x0=0):
    def pt(x,z,v):
        x+=x0;z+=z0
        return (x,-58.5+.013*x*x+.010*(z-374)**2+offset+v,z)
    if half:
        outline=[(xr*cos(i*pi/20),-zr*sin(i*pi/20)) for i in range(21)]
        outline+=[(xr*t/5,0) for t in range(-4,5)]
    else:outline=[(xr*cos(i*pi/24),zr*sin(i*pi/24)) for i in range(48)]
    rows=[]
    for a,v in [(1,12 if name=='Órbita' else 3),(1,0),(.67,-.12),(.33,-.21)]:
        rows.append([pt(x*a,z*a-(1-a)*zr*.41 if half else z*a,v) for x,z in outline])
    return lathe(name,eyes,H,rows,h,smooth=True)
eye_patch('Órbita',26.4,17.15,375.8,.65,'3a2322',True)
eye_patch('Esclerótica',24.3,15,375.2,0,'fff2d9',True)
eye_patch('Iris',6.7,6.9,374.5,-.75,'462820')
eye_patch('Pupila',5.48,5.9,374.9,-1.10,'0f0910')
eye_patch('Reflejo',1.18,1.2,372.5,-1.65,'ffdec0',False,-2.7)
def arch(z,curve,width,r,off=0):
    return [(width*t,-58.5+.013*(width*t)**2+off,z+curve*t*t,r*(1.0-.65*abs(t)**5),r*1.1) for t in [j/10 for j in range(-10,11)]]
tube('Párpado superior',eyes,H,arch(379.1,-1.5,31,4.25,.45),'956953',8)
tube('Línea de mirada',eyes,H,arch(375.1,-.9,30.6,1.86,-1.3),'1e1318',8)
tube('Boca',eyes,H,[(-11,-45.2,340,.14),(-7,-46.4,341,.83),(0,-46.98,341.3,1),(7,-46.4,341,.83),(11,-45.2,340,.14)],'301c20',7)
for s in [-1,1]:
    su='.L' if s>0 else '.R'
    ring('Cilindro'+su,ears,H,[(40,16),(44,21),(47,21),(48,18.5),(57,17),(60,15),(60.5,13),(58,12),(58,10)],
         ['4c3028','2b1c20','885943','79513f','a27353','462a23','2a191b','58362d'],20,(0,-7,377),'x',s,caps=['301d19','492c26'])
    ring('Aro'+su,ears,H,[(46,21.5),(47.4,21.5),(48.3,20)],['af7d58','3b2321'],20,(0,-7,377),'x',s)
    ring('Tapón'+su,ears,H,[(57.8,11),(59,10),(59.5,9)],['3c2521','58382e'],20,(0,-7,377),'x',s,caps=['25151b','57352d'])


# Cut the mantle in three panels. Pattern coordinates follow the shoulder roll.
C='Manto'
def fabric(name,grid,uvs,back):
    w=len(grid[0]);h=len(grid)
    vertices=sum(grid,[]);uvs=sum(uvs,[]);faces=[]
    for j in range(h-1):
        for i in range(w-1):
            a=j*w+i;faces.append((a,a+1,a+1+w,a+w))
    if (back and grid[0][0][0]>0) or (not back and grid[1][1][0]<0):faces=[f[::-1] for f in faces]
    ob=make(name,cloth,C,vertices,faces,'Jogo',lambda i,f:uvs[i],True)
    ob.data.materials.append(mat('302e20'))
    mod=ob.modifiers.new('Forro','SOLIDIFY');mod.thickness=2.25/S;mod.offset=0
    mod.material_offset_rim=1;mod.use_even_offset=False
    return ob
def roll(u):
    return 326+10*sin(u*pi*.8)+1.9*cos(u*5*pi)
def ripple(u):
    return -4.7*cos(u*4*pi)+2.6*cos(8*pi*u)-1.4*cos(11*pi*u)
n=28
back=[];uvs=[]
for j in range(18):
    row=[];uv=[]
    for i in range(-n,n+1):
        u=abs(i)/n
        if j<4:
            y=[0,32,46,54][j]
            x=162*u
            z=roll(u)-[0,1,5,19][j]
            pz=z+[36,13,4,0][j]
        else:
            t=(j-3)/14
            x=(162+27*t-14*sin(pi*t))*u
            z=(roll(u)-19)*(1-t)+t*(94-45*u**1.6+5*cos(4*pi*u)-3*cos(9*pi*u))
            y=54+48*t-73*(u**4)*t+ripple(u)*(.4+t*1.1)+3*sin(3*t*pi)*cos(5*u*pi)
            pz=z
        x=x if i>=0 else -x
        row.append((x,y,z));uv.append(((x+205)*1024/410,pz*1024/410))
    back.append(row);uvs.append(uv)
fabric('Capa | espalda',back,uvs,True)
for s in [-1,1]:
    grid=[];uvs=[]
    for j in range(11):
        row=[];uv=[]
        for i in range(n+1):
            u=i/n
            x=162*u
            if j<4:
                y=[0,-32,-46,-52][j]
                z=roll(u)-[0,1,4,9][j]
                pz=z+[32,13,4,0][j]
            else:
                t=(j-3)/7
                end=285-36*sin(pi*u**.67)+45*u**3+2.1*sin(5*pi*u)
                z=(roll(u)-9)*(1-t)+end*t
                y=-52-(15*(1-u)**1.5+5.3*sin(pi*u)+ripple(u)*.5)*sin(t*pi*.74)
                x+=t*(6*sin(pi*u)-1.5*u)
                pz=z
            row.append((s*x,y,z));uv.append(((s*x+205)*1024/410,1024+(pz-175)*1024/410))
        grid.append(row);uvs.append(uv)
    fabric('Esclavina'+('.L' if s>0 else '.R'),grid,uvs,False)
    tube('Orla',cloth,C,[(*p,1.28) for p in row],'393620',6)
    for u,q in [(.23,1),(.45,-1)]:
        x=162*u
        tube('Drapeado',cloth,C,[(s*6,-64,287,.12),(s*x*.52,-65+3*u,287+q*3,.95),(s*x,-62.2,289+q*10,.12)],'514e31',5)
tube('Dobladillo',cloth,C,[(*p,1.45) for p in back[-1]],'383622',6)
ring('Broche',cloth,C,[(62,6.3),(67,7.4),(69,5.7),(70,4)],['281c19','b08354','775037'],12,(0,0,289),'y',caps=['332321','301e19'])
# A folded hood fills the space between nape and collar.
hood=[];huv=[]
for j in range(9):
    row=[];tex=[]
    for i in range(-16,17):
        u=i/16;t=j/8
        x=87*u*(1-.17*t)
        y=59-51*u*u+16*t+6*sin(pi*t)-23*u*u*t
        z=351-14*u*u-(68-51*abs(u)**1.35)*t
        row.append((x,y,z));tex.append(((x+205)*1024/410,(z-31)*1024/410))
    hood.append(row);huv.append(tex)
fabric('Capucha',hood,huv,True)
tube('Costura capucha',cloth,C,[(*p,1.44) for p in hood[-1]],'484728',6)
# Layered fleece. Each clump tapers in the tangent direction of the collar.
def collar(t):
    return Vector((76*sin(t),-68*cos(t)-3,302+55*min(1,abs(sin(t*.5))*1.37)**.91))
def basis(t):
    d=(collar(t+.003)-collar(t-.003)).normalized()
    z=d.cross(Vector((sin(t),-cos(t),0))).normalized()
    r=d.cross(z).normalized()
    return -r,-z
def wool(t,a,r):
    v,z=basis(t)
    return collar(t)+(v*cos(a)+z*sin(a))*r
for s in [-1,1]:
    def pt(t,a,r):
        x,y,z=wool(t,a,r)
        return Vector((x*s,y,z))
    rows=[]
    for j in range(33):
        t=.006+pi*j/32
        rows.append([pt(t,2*pi*i/12,(15+1.3*cos(i*3+t*28))*min(1,.32+2.2*t)) for i in range(12)])
    lathe('Cuello de lana',fur,C,rows,'c6b8aa',smooth=True)
    for l,a in enumerate([-.78,.02,.92,1.85]):
        for i in range(11):
            t=(i+.52+.16*(l%2))*pi/11
            rr=random.Random(i*37+l*9)
            R=rr.uniform(9.1,12.1)
            A=a+rr.uniform(-.12,.12)
            rows=[]
            for j,(u,r,h) in enumerate([(-.245,.055,15),(-.125,.66,14.7),(-.025,1,14),(.069,.87,13),(.146,.38,11)]):
                tt=max(.009,min(pi+.025,t+u))
                ang=A+u*1.8
                factor=min(1,.22+tt*2.58)
                rows.append([pt(tt,ang+.63*cos(2*pi*b/7)*r,(h+R*r*sin(2*pi*b/7)*.78)*factor) for b in range(7)])
            lathe('Mechón',fur,C,rows,rr.choice(['d8ccbf','e3d8cb','f1eadf','e0d4c8'] if l else ['bcafa3','c3b5aa','d3c6bc']),smooth=True)
# Carved staff with a ball-shaped pommel, two sockets and a metal shoe.
X0=257
B='Bastón'
profile=[(8,4),(16,4.5),(85,5.1),(138,6.4),(168,7.5),(178,6.8),(184,8),(190,7)]
rows=[[(X0+sin(a)*r,cos(a)*r,z) for a in [i*pi/8 for i in range(16)]] for z,r in profile]
lathe('Vara',staff,B,rows,lambda j,i:['79513c','916146','80533c','9e6a4e','895940','986547','724831','855138'][i%8])
for i in range(9):
    a=i*pi*2/9
    path=[]
    for z,r,w in [(23+i*4,4.75,.06),(70+i*3,5,.4),(112+i,5.65,.27),(130+i*4,6.44,.54),(164,7.25,.03)]:
        path.append((X0+r*sin(a+.025*cos(z)),r*cos(a+.025*cos(z)),z,w))
    tube('Veta',staff,B,path,'4b3024',5,(1,0,0))
ring('Contera',staff,B,[(0,4),(1,5.6),(12,5.6),(13,6),(16,6),(17,4.7)],['372c26','ac9582','514037','d7c4ae','5c4534'],14,(X0,0,0))
ring('Virola',staff,B,[(166,7.4),(168,8.4),(171,8.4),(172,7.8),(179,9),(182,10)],['41251d','cfaa73','573928','43291e','bf965d'],16,(X0,0,0))
ring('Pomo',staff,B,[(176,8),(178,13),(184,17),(192,19),(200,17),(206,12),(209,6),(209.6,3)],
     ['5e4130','82614b','a28266','bea38a','ccb598','e2c9ab','a07050'],20,(X0,0,0))
for s in [-1,1]:
    ring('Nudo',staff,B,[(13,9),(16.7,10),(18.7,8.6),(19.1,7.1),(19.5,6)],['634531','d1ae83','754d34','4b2d20'],16,(X0,0,192),'y',s,caps=['26181a','523528'])



# Shared colour atlas for the interchange mesh, with palette swatches for plain faces.
swatches={}
for i,h in enumerate(materials):
    if h=='Jogo':continue
    x=1024+i%16*64;y=512+i//16*64
    atlas[y:y+64,x:x+64]=rgb(h)
    swatches[h]=((x+32)/N,(y+32)/N)
image=bpy.data.images.new('Jogo_Albedo',N,N,alpha=False)
px=np.ones((N,N,4),np.float32);px[:,:,:3]=lin(atlas.clip(0,255))
# Byte images expect encoded sRGB values in pixels. Keep the deep painted
# shadows of the textile and wood, but match the solid materials exactly.
px[:,:,:3]+=.24*(atlas.clip(0,255)/255-px[:,:,:3])
px[512:,1024:,:3]=atlas[512:,1024:]/255
image.pixels.foreach_set(px.ravel());image.update();image.pack()
nt=mat('Jogo').node_tree
node=nt.nodes.new('ShaderNodeTexImage');node.image=image;node.location=(-480,280)
nt.links.new(node.outputs[0],nt.nodes.get('Principled BSDF').inputs[0])
# Rigid limbs and a weighted cape on a neutral T skeleton.
def active(o):
    bpy.ops.object.select_all(action='DESELECT')
    o.select_set(True);bpy.context.view_layer.objects.active=o
skeleton=bpy.data.armatures.new('Jogo')
arm=bpy.data.objects.new('Jogo',skeleton);rig.objects.link(arm)
active(arm);arm.show_in_front=True;skeleton.display_type='OCTAHEDRAL'
bpy.ops.object.mode_set(mode='EDIT')
def bone(n,head,tail,parent=None):
    b=skeleton.edit_bones.new(n);b.head=W(head);b.tail=W(tail)
    if parent:b.parent=skeleton.edit_bones[parent]
bone('Root',(0,0,0),(0,0,48))
bone(P,(0,0,159),(0,0,197),'Root')
bone(T,(0,0,197),(0,0,323),P)
bone(H,(0,-4,323),(0,-4,432),T)
bone(C,(0,12,319),(0,55,264),T)
bone('Capa',(0,55,264),(0,73,177),C)
bone('Faldón',(0,73,177),(0,96,76),'Capa')
for s in [-1,1]:
    su='.L' if s>0 else '.R'
    bone('Brazo'+su,(s*87,0,285),(s*145,0,285),T)
    bone('Antebrazo'+su,(s*145,0,285),(s*181,0,285),'Brazo'+su)
    bone('Mano'+su,(s*181,0,285),(s*214,0,285),'Antebrazo'+su)
    bone('Muslo'+su,(s*46,0,172),(s*46,0,81),P)
    bone('Pierna'+su,(s*46,0,81),(s*46,0,33),'Muslo'+su)
    bone('Pie'+su,(s*46,0,33),(s*46,-54,12),'Pierna'+su)
bpy.ops.object.mode_set(mode='OBJECT')
for o,b in parts:
    if b==B:
        center=W((X0,0,146))
        for v in o.data.vertices:v.co-=center
        o.location=center
        continue
    o.parent=arm
    if o.name in ('Capa | espalda','Dobladillo'):
        groups=[o.vertex_groups.new(name=b) for b in (C,'Capa','Faldón')]
        for v in o.data.vertices:
            z=v.co.z*S
            a=max(0,min(1,(z-213)/72));d=max(0,min(1,(202-z)/66))
            for g,w in zip(groups,(a,1-a-d,d)):
                if w>0:g.add([v.index],w,'REPLACE')
    else:o.vertex_groups.new(name=b).add(list(range(len(o.data.vertices))),1,'REPLACE')
    o.modifiers.new('Pose','ARMATURE').object=arm
handle=bpy.data.objects.new('Agarre',None)
staff.objects.link(handle);handle.location=W((X0,0,146));handle.empty_display_size=.17
for o,b in parts:
    if b==B:o.parent=handle;o.location=(0,0,0)
sc.render.engine='CYCLES'
sc.cycles.samples=8 if final else 3
sc.cycles.use_denoising=True
sc.cycles.max_bounces=2
sc.render.film_transparent=True
sc.render.resolution_percentage=100
sc.render.image_settings.file_format='PNG';sc.render.image_settings.color_mode='RGBA'
sc.view_settings.view_transform='Standard'
sc.world=bpy.data.worlds.new('Ambiente');sc.world.use_nodes=True
sc.world.node_tree.nodes.get('Background').inputs[0].default_value=(.43,.43,.48,1)
def area(n,p,power,size,tint):
    l=bpy.data.lights.new(n,'AREA');l.energy=power;l.shape='DISK';l.size=size;l.color=tint
    o=bpy.data.objects.new(n,l);studio.objects.link(o)
    o.location=Vector(p);o.rotation_euler=(Vector((0,0,5.3))-o.location).to_track_quat('-Z','Y').to_euler()
area('Luz principal',(-7,-9.2,15),1090,6,(1,.89,.77))
area('Relleno',(7,-7,9),625,7,(.79,.83,1))
area('Recorte',(4,6,12),1120,5,(1,.85,.67))
area('Luz trasera',(-7,8,8),720,6,(.84,.89,1))
cams=[]
def cam(n,a,e,size,z=225,x=0):
    l=bpy.data.cameras.new(n);l.type='ORTHO';l.ortho_scale=size/S
    o=bpy.data.objects.new(n,l);studio.objects.link(o)
    v=Vector((sin(radians(a))*cos(radians(e)),-cos(radians(a))*cos(radians(e)),sin(radians(e))))
    o.location=W((x,0,z))+v*23;o.rotation_euler=(-v).to_track_quat('-Z','Y').to_euler()
    cams.append(o)
cam('Frente',0,0,543,225,27)
cam('Tres cuartos',29,9,530,222,18)
cam('Espalda',180,4,543,225,27)
cam('Rostro',12,7,222,369)
cam('Perfil',90,0,500)
cam('Picado',-33,40,570)
sc.camera=cams[0]
def render(i):
    staff.hide_render=i in (3,4,5)
    sc.camera=cams[i]
    sc.cycles.samples=5 if final else 3
    sc.render.resolution_x=sc.render.resolution_y=(1280 if i in (0,1,2) else 940) if final else (730 if i!=3 else 600)
    sc.render.filepath=str(out/(cams[i].name+'.png'))
    bpy.ops.render.render(write_still=True)
def checks():
    graph=bpy.context.evaluated_depsgraph_get();tris=0;bad=[];mx=0;mn=100
    for o,b in parts:
        ev=o.evaluated_get(graph);bm=bmesh.new();bm.from_mesh(ev.data)
        tris+=sum(len(f.verts)-2 for f in bm.faces)
        if any(not e.is_manifold or not e.is_contiguous for e in bm.edges) or any(f.calc_area()<1e-10 for f in bm.faces):bad.append(o.name)
        bm.free()
        for p in ev.bound_box:
            z=(ev.matrix_world @ Vector(p)).z
            mn=min(mn,z);mx=max(mx,z)
    print('CHECK',len(parts),tris,mn,mx,bad,flush=True)
    if final:assert not bad
checks()
if not final:
    for i in (0,3,2,1,4,5):
        if str(i) in args:render(i)




def save_model():
    sc.camera=cams[0]
    sc.render.resolution_x=sc.render.resolution_y=1400
    sc.render.filepath='//Jogo_'
    sc['Escala']='1 unidad por stud de diseño. Altura 10. Frente -Y.'
    sc['Pose']='Jogo controla el cuerpo y la capa. Agarre controla el bastón independiente.'
    # Centre origins on the actual parts for convenient editing.
    for o,b in parts:
        if b==B:continue
        mid=sum((Vector(p) for p in o.bound_box),Vector())/8
        for v in o.data.vertices:v.co-=mid
        o.location=mid
    bpy.context.view_layer.update()
    active(arm)
    for a in bpy.context.screen.areas:
        if a.type=='VIEW_3D':
            sp=a.spaces.active;sp.overlay.show_overlays=False
            sp.region_3d.view_perspective='CAMERA';sp.region_3d.view_camera_zoom=5
            sp.shading.type='SOLID';sp.shading.light='STUDIO';sp.shading.color_type='TEXTURE'
            sp.shading.show_cavity=True;sp.shading.cavity_type='WORLD'
            sp.shading.background_type='VIEWPORT';sp.shading.background_color=(.032,.03,.037)
    bpy.ops.wm.save_as_mainfile(filepath=str(out/'Jogo.blend'),compress=True)
def export():
    # Evaluate bevel and thickness while preserving weights. Palette UVs use a
    # small patch of the same atlas to keep the number of materials at one.
    graph=bpy.context.evaluated_depsgraph_get()
    items=[];groups={}
    for o,b in parts:
        me=bpy.data.meshes.new_from_object(o.evaluated_get(graph),preserve_all_data_layers=True,depsgraph=graph)
        items.append((o,me))
        label=o.users_collection[0].name.split('|')[-1].strip()
        if label in ['Brazos','Piernas']:label=b
        if label in ['Rostro','Volcán','Cilindros']:label='Cabeza'
        if label=='Cuello' and o.name.startswith('Mechón'):label='Lana'
        if label=='Capa' and o.name in ['Capa | espalda','Dobladillo']:label='Manto'
        groups.setdefault(label,[]).append(o)
    for o,me in items:
        o.modifiers.clear();o.data=me
        layer=me.uv_layers.active or me.uv_layers.new(name='UVMap')
        for f in me.polygons:
            m=me.materials[f.material_index]
            if m!=mat('Jogo'):
                x,y=swatches[m.name.split()[-1]]
                for j,l in enumerate(f.loop_indices):
                    a=2*pi*j/len(f.loop_indices)
                    layer.data[l].uv=(x+.004*cos(a),y+.004*sin(a))
            f.material_index=0
        me.materials.clear();me.materials.append(mat('Jogo'))
    merged=[]
    for group,objects in groups.items():
        o=objects[0];active(o)
        for p in objects:p.select_set(True)
        if len(objects)>1:bpy.ops.object.join()
        o.name='Jogo_'+group
        o.data.name=o.name
        if group==B:
            prop=o
            prop.parent=None
            prop.location=Vector()
        else:
            merged.append(o)
            assert all(abs(sum(g.weight for g in v.groups)-1)<.0001 for v in o.data.vertices),o.name
            o.modifiers.new('Pose','ARMATURE').object=arm
        print('GROUP',o.name,sum(len(p.vertices)-2 for p in o.data.polygons))
    def glb(name,main,others):
        active(main)
        for o in others:o.select_set(True)
        bpy.ops.export_scene.gltf(filepath=str(out/(name+'.glb')),export_format='GLB',use_selection=True,export_animations=False,export_skins=True,export_yup=True)
    glb('Jogo',arm,merged)
    # Only swatches are needed for the separate prop.
    palette=bpy.data.images.new('Baston_Albedo',128,128,alpha=False)
    colors=np.ones((128,128,4),np.float32)
    colors[:,:,:3]=atlas[516:1536:8,1028:2048:8]/255
    palette.pixels.foreach_set(colors.ravel());palette.update();palette.pack()
    node.image=palette
    for l in prop.data.uv_layers.active.data:
        u,v=l.uv
        l.uv=(2*u-1,2*v-.5)
    glb('Baston',prop,[])
if final:
    save_model()
    if 'skip_render' not in args:
        for i in [0,1,2,3,4,5]:render(i)
    export()
elif 'export' in args:export()




