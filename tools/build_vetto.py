"""Generador local para Blender 5.3. Trabaja en coordenadas de la ficha frontal."""
import bpy, bmesh, sys, math
from pathlib import Path
from math import sin,cos,pi,sqrt
from mathutils import Vector,Quaternion
assert bpy.app.background
out=Path(__file__).resolve().parents[1]/'art'/'Personajes'/'Vetto'
out.mkdir(exist_ok=True,parents=True)
args=sys.argv[sys.argv.index('--')+1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
sc.name='Vetto'
bpy.context.preferences.filepaths.save_version=0
def coll(n):
    c=bpy.data.collections.new(n)
    sc.collection.children.link(c)
    return c
sk,body,face,mane,armor,neck,belt,silk,legs=[coll(n) for n in ['00 | Esqueleto','01 | Anatomía','02 | Rostro','03 | Melena','04 | Hombreras','05 | Collar','06 | Cinturón y tabardo','07 | Manto','08 | Piernas y sandalias']]
colors=dict(skin='c78f66',light='daa57b',warm='b97852',shade='935535',brown='643521',ink='221521',coal='181521',leather='322837',black='100e18',blood='ac2620',red='d13b23',eye='fff0ce',amber='ffb306',white='fff9ef',ivory='d2c8d7',gold='e8ad48',shine='ffe19a',brass='ad682a',darkgold='784018',hair='e9ae58',sun='ffd586',honey='c98b42',root='99562c',tip='ffe6a7',purple='40235e',violet='623d88',plum='251637',trim='bfb9de',metal='807799',pearl='e6e2ff',cloth='e7e5fb',fold='c1bedb',crease='918aa9',pants='83788d',hem='aba0ac',sea='027bd1',ice='43d8ff',deep='13397e')
def rgb(h):return tuple(((int(h[k:k+2],16)/255+.055)/1.055)**2.4 for k in (0,2,4))+(1,)
mats={}
for n,h in colors.items():
    m=mats[n]=bpy.data.materials.new(n)
    m.use_nodes=True
    m.diffuse_color=rgb(h)
    bs=next(a for a in m.node_tree.nodes if a.type=='BSDF_PRINCIPLED')
    bs.inputs['Base Color'].default_value=m.diffuse_color
    metal=n in ['gold','shine','brass','trim','metal','sea','ice','deep']
    bs.inputs['Metallic'].default_value=.33 if metal else 0
    bs.inputs['Roughness'].default_value=.31 if metal else .68
    bs.inputs['Specular IOR Level'].default_value=.25
def W(p):return Vector((p[0],p[1],540-p[2]))/52
def side(s):return '.L' if s==1 else '.R'
def P(s,p):return (s*p[0],*p[1:])
def mesh(n,v,f,c):
    data=bpy.data.meshes.new(n)
    data.from_pydata([W(p) for p in v],[],f)
    cs=c if isinstance(c,list) else [c]*len(f)
    names=list(dict.fromkeys(cs))
    for k in names:data.materials.append(mats[k])
    for a,k in zip(data.polygons,cs):a.material_index=names.index(k)
    bm=bmesh.new()
    bm.from_mesh(data)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    assert all(e.is_manifold for e in bm.edges),n
    bm.to_mesh(data)
    bm.free()
    data.update()
    ob=bpy.data.objects.new(n,data)
    C.objects.link(ob)
    ob['joint']=B
    return ob
def bridge(n,rings,c):
    k=len(rings[0])
    vs=sum(rings,[])
    fs=[];cs=[]
    for i in range(len(rings)-1):
        for j in range(k):
            a=i*k+j;b=i*k+(j+1)%k
            fs.append((a,b,b+k,a+k))
            cs.append(c(i,j) if callable(c) else c)
    fs.extend([tuple(range(k)),tuple(range(len(vs)-k,len(vs)))])
    cs.extend([cs[0],cs[-1]])
    return mesh(n,vs,fs,cs)
def rect(w,d,t=.25):
    return [(w*a,d*b) for a,b in [(-1+t,-1),(1-t,-1),(1,-1+t),(1,1-t),(1-t,1),(-1+t,1),(-1,1-t),(-1,-1+t)]]
def loft(n,rows,c,s=1,t=.25):
    return bridge(n,[[(s*(x+a),y+b,z) for a,b in rect(w,d,t)] for z,x,y,w,d in rows],c)
def block(n,x,y,z,w,d,h,c,s=1,b=2,t=.2):
    return loft(n,[(z+u,x,y,w/2-v,d/2-v) for u,v in [(-h/2,b),(-h/2+b,0),(h/2-b,0),(h/2,b)]],c,s,t)
def line(n,pts,r,c,s=1,k=8,axis=(0,1,0)):
    rings=[]
    for i,p in enumerate(pts):
        tangent=(Vector(pts[min(i+1,len(pts)-1)])-Vector(pts[max(i-1,0)])).normalized()
        U=Vector(axis).cross(tangent).normalized()
        if not U.length:U=Vector((1,0,0))
        V=tangent.cross(U).normalized()
        rad=r[i] if isinstance(r,list) else r
        w,d=rad if isinstance(rad,tuple) else (rad,rad)
        rings.append([P(s,Vector(p)+U*(w*cos(j*2*pi/k))+V*(d*sin(j*2*pi/k))) for j in range(k)])
    return bridge(n,rings,c)
def plate(n,poly,y,depth,c,s=1,bulge=0):
    def y0(x,z):return y(x,z) if callable(y) else y
    front=[(s*x,y0(x,z),z) for x,z in poly]
    back=[(x,a+depth,z) for x,a,z in front]
    if not bulge:return bridge(n,[front,back],c)
    k=len(poly)
    mid=sum(map(Vector,front),Vector())/k-Vector((0,bulge,0))
    return mesh(n,front+back+[mid],[(j,(j+1)%k,2*k) for j in range(k)]+[(j,(j+1)%k,(j+1)%k+k,j+k) for j in range(k)]+[tuple(range(k,2*k))],c)
def oval(n,x,y,z,w,d,h,c,s=1,k=10):
    return bridge(n,[[(s*(x+w*a*cos(j*2*pi/k)),y+d*a*sin(j*2*pi/k),z+h*b) for j in range(k)] for a,b in [(.32,-.96),(.8,-.6),(1,0),(.8,.6),(.32,.96)]],c)
def disc(n,x,y,z,w,h,c,s=1,k=12,depth=2):
    return plate(n,[(x+w*cos(j*2*pi/k),z+h*sin(j*2*pi/k)) for j in range(k)],y,depth,c,s)
def arc(n,x,y,z,w,h,r,c,s=1,start=0,end=2*pi,k=16):
    return line(n,[(x+w*cos(a),y,z+h*sin(a)) for a in [start+(end-start)*j/k for j in range(k+1)]],r,c,s,6)
C=body;B='Torso'
loft('Tronco',[(115,0,1,48,32),(129,0,0,86,40),(162,0,0,95,43),(192,0,0,81,42),(219,0,0,69,37),(268,0,0,63,34),(285,0,0,68,36)],'skin',t=.34)
loft('Cuello',[(83,0,0,28,27),(116,0,0,31,30),(139,0,0,56,30),(154,0,0,40,32)],'warm')
for s in [-1,1]:
    plate('Pectoral',[(1,156),(18,132),(53,125),(80,137),(87,166),(75,187),(40,199),(9,196),(2,187)],lambda x,z:-43+max(x-51,0)*.47,24,'light',s,16)
    plate('Clavícula',[(4,155),(27,123),(58,120),(37,131)],-43,12,'skin',s,5)
    for i,(z,w) in enumerate([(198,35),(217,32),(237,29)]):
        plate('Recto abdominal',[(2,z+3),(w-5,z-2),(w+3,z+4),(w-2,z+17),(7,z+19),(1,z+14)],-41+i*1.7,15,'skin',s,7)
    for i in range(3):
        x=40-3*i;z=198+i*18
        plate('Oblicuo',[(x,z+7),(x+24,z-6),(x+21,z+8),(x+1,z+23),(x-4,z+17)],lambda x,z:-39+max(x-43,0)*.52,12,'skin',s,6)
    B='UpperArm'+side(s)
    def arm(n,rows,c):
        return bridge(n,[[(s*x,a,170+b) for a,b in rect(d,h,.26)] for x,d,h in rows],c)
    arm('Bíceps',[(77,32,31),(99,43,44),(125,43,45),(150,37,39),(160,33,34)],'skin')
    oval('Haz anterior',126,-29,181,32,17,29,'skin',s,8)
    B='Forearm'+side(s)
    arm('Antebrazo',[(146,32,34),(157,37,39),(171,38,42),(193,35,38),(205,32,34)],'light')
    B='Hand'+side(s)
    arm('Puño',[(193,31,34),(200,35,38),(225,35,38),(232,30,33)],'light')
    arm('Vendaje exterior',[(224,35.5,38.5),(230,35.5,38.5),(235,31,34)],'coal')
    block('Pulgar',205,-31,185,30,16,26,'skin',s,4)
    for z in (150,165,180):plate('Nudillo',[(214,z),(225,z-1),(225,z+1)],-35.3,2,'warm',s)
    B='Forearm'+side(s)
    for i in range(7):
        z=134+i*10
        plate('Mechón de antebrazo',[(179,z-3),(191+i%2*5,z+4),(184,z+4),(190,z+10),(175,z+3)],lambda x,z:-38+max(abs(z-170)-26,0)*.7,8,'warm',s,1)
    B='Torso'
C=face;B='Head'
loft('Mandíbula y cráneo',[(32,0,-2,24,25),(44,0,-3,35,33),(64,0,-5,36,36),(81,0,-5,35,36),(99,0,-7,31,34),(114,0,-10,15,30),(116,0,-9,10,25)],'skin',t=.27)
for s in [-1,1]:
    oval('Oreja',35,-10,78,7,7,13,'skin',s,8)
    oval('Interior oreja',37,-15,78,4,3,8,'warm',s,8)
    plate('Plano del pómulo',[(18,83),(32,74),(30,94),(24,98),(22,89)],lambda x,z:-42+max(0,x-24)*.99,6,'skin',s,3)
    plate('Cuenca',[(3,70),(30,64),(24,76),(18,78),(8,78)],-42.5,4,'brown',s)
    plate('Delineado',[(4,71),(29,66),(23,76),(18,77),(9,77)],-43,3,'black',s)
    plate('Esclerótica',[(7,72),(25,68.6),(21.5,75),(17,76),(10,75.7)],-43.5,2,'eye',s)
    disc('Iris | borde',15.6,-44,72.1,3.85,3.8,'ink',s)
    disc('Iris | ámbar',15.6,-44.35,72.25,3.1,3.05,'amber',s)
    disc('Pupila',15.6,-44.7,71.75,1.45,2.2,'black',s,8)
    disc('Destello',16.85,-45,71.4,.72,.72,'white',s,6)
    plate('Párpado',[(4,70),(30,64),(26,69.5),(6,73.2)],-45.3,4,'ink',s)
    plate('Arco superciliar',[(2,69),(5,62),(20,61),(32,57),(28,66),(7,71)],lambda x,z:-46+max(x-21,0)*.65,9,'skin',s,3)
    plate('Ceja | sombra',[(3,68),(13,65),(32,58),(27,65),(8,71),(4,71)],lambda x,z:-50+max(x-20,0)*.65,5,'brown',s)
    plate('Ceja | oro',[(4,67),(13,64),(31,57),(26,63),(8,69)],lambda x,z:-51.6+max(x-20,0)*.65,4,'honey',s,1)
    plate('Entrecejo',[(2,65),(8,54),(5,62)],-41.8,3,'shade',s)
    plate('Marca escarlata',[(3,77.4),(10,80),(21,80),(24,78),(24,80),(32,73),(26,84),(20,82),(9,82),(6,85),(8,81)],lambda x,z:-44.5+max(x-23,0)*.72,4,'blood',s)
    plate('Comisura',[(17,87),(24,84),(26,85),(23,86),(21,94),(21,88)],-43,4,'brown',s)
    plate('Surco',[(15,103),(11,109),(4,111),(10,107)],-41.6,4,'warm',s)
plate('Nariz',[(0,68),(3,78),(6,85),(1.5,89),(-1.5,89),(-6,85),(-3,78)],-42,6,'light',1,13)
for s in [-1,1]:
    plate('Aleta nasal',[(1,87),(5,84),(6,85),(2,88)],lambda x,z:-51+x,5,'brown',s)
def smile(x):return 93-6.7*(abs(x)/21)**2
def chin(x):return 105-17*(abs(x)/21)**3
xs=list(range(-21,22,3))
plate('Sonrisa',[(x,smile(x)-1.4) for x in xs]+[(x,chin(x)) for x in xs[::-1]],lambda x,z:-45+.005*x*x,6,'ink')
for s in [-1,1]:
    for j in range(5):
        x=2.05+j*3.97
        mid=(smile(x)+chin(x))/2
        for i in [0,1]:
            a,b=(smile(x),mid+.3) if not i else (mid+1,chin(x)-.95)
            if j==4:a-=.4;b+=.45
            w=1.84
            def tooth(u,v):return (x+u*w,a+(b-a)*v-u*x*.083)
            plate('Diente '+('superior' if not i else 'inferior'),[tooth(u,v) for u,v in [(-.68,0),(.69,0),(1,.23),(.96,.72),(.55,1),(-.58,1),(-1,.7),(-1,.22)]],lambda x,z:-46.3+.005*x*x,3,'white' if not i else 'ivory',s,.85)
plate('Labio inferior',[(-12,105),(0,106),(12,105),(6,108),(-6,108)],-42,3,'shade')
# Melena con mechones de sección romboidal y puntas curvas
C=mane
loft('Núcleo de la melena',[(23,0,4,12,14),(31,0,5,32,32),(57,0,9,43,40),(96,0,20,54,42),(134,0,31,68,34)],'honey',t=.46)
def lock(n,rows,s=1,back=False,dark=False):
    pts=[p[:3] for p in rows]
    rad=[p[3:] for p in rows]
    def shade(i,j):
        pal=['hair','sun','hair','honey','root','honey','hair','sun'] if back else ['honey','root','root','honey','hair','sun','hair','honey']
        val=pal[j]
        if dark:val={'sun':'hair','hair':'honey','honey':'root'}.get(val,val)
        return val
    line(n,pts,rad,shade,s)
for s in [-1,1]:
    lock('Flequillo',[(1,-36,45,2,3),(10,-37,34,9,9),(21,-34,31,10,10),(31,-31,41,10,11),(37,-32,61,8,10),(39,-32,83,7,8),(46,-28,102,5,6),(53,-26,110,.35,.4)],s)
    lock('Cresta',[(1,-28,36,3,3),(9,-21,29,9,10),(21,-10,32,11,11),(34,0,46,13,14),(49,-5,71,14,14),(68,-10,97,13,12),(88,-11,113,8,8),(108,-10,116,.3,.3)],s)
    lock('Sien',[(27,-23,40,5,5),(38,-20,56,11,11),(47,-19,80,12,10),(65,-20,105,13,9),(86,-19,123,.4,.4)],s)
    lock('Patilla',[(34,-13,72,6,7),(42,-17,93,9,9),(54,-23,119,10,9),(67,-29,133,.4,.4)],s,False,True)
    lock('Hebra al viento',[(23,1,34,2,2),(45,4,58,3,3),(65,3,72,2,2),(88,6,80,1.8,2),(102,9,92,1,1),(103,10,102,.2,.2)],s)
    lock('Hebra lateral',[(34,3,47,2,3),(58,-5,82,5,6),(84,-4,97,4,5),(108,1,103,2,3),(121,6,116,.25,.25)],s)
    B='Mane'+side(s)
    for j,rows in enumerate([
    [(39,23,65,12,17),(74,30,113,23,20),(95,35,158,23,23),(102,34,212,19,21),(119,31,238,13,14),(130,26,251,7,8),(141,20,250,.4,.4)],
    [(43,32,80,9,11),(83,46,126,25,19),(92,46,182,24,24),(113,44,219,19,22),(126,36,242,12,12),(128,31,259,5,6),(123,24,270,.4,.4)],
    [(46,33,83,13,12),(66,49,125,23,23),(76,51,181,27,28),(96,49,218,27,23),(101,43,253,20,23),(108,35,278,12,14),(128,26,292,.3,.3)],
    [(39,37,62,11,10),(54,58,104,22,21),(58,61,167,30,25),(73,65,226,25,24),(90,64,259,14,12),(103,57,270,.3,.3)],
    [(26,38,59,13,12),(32,60,129,29,22),(41,64,206,34,28),(56,66,253,23,21),(69,61,281,14,13),(82,53,300,.4,.4)],
    [(5,38,71,10,10),(18,58,134,28,26),(20,76,200,30,23),(24,78,258,23,22),(32,72,281,13,15),(54,62,300,.4,.4)],
    [(16,32,43,7,8),(31,57,90,17,15),(43,76,143,20,18),(55,84,190,16,16),(66,81,219,8,9),(82,73,234,.4,.4)],
    [(15,11,31,8,8),(30,35,49,15,15),(46,54,83,18,18),(60,70,126,21,19),(82,77,162,15,15),(99,75,180,8,9),(114,68,184,.4,.4)],
    [(4,5,27,6,6),(13,31,38,15,16),(24,51,68,18,19),(28,72,111,20,18),(32,87,150,18,17),(41,94,186,11,12),(58,93,204,.4,.4)]
    ]):lock('Guedeja %02d'%j,rows,s,True,j in (0,3))
    B='Head'
B='Mane'
lock('Mechón central largo',[(0,51,91,12,12),(0,73,143,24,22),(0,90,212,24,19),(0,93,258,18,15),(0,82,294,10,10),(0,70,314,.4,.4)],1,True)
lock('Mechón central corto',[(0,7,27,9,8),(0,38,47,15,14),(0,62,85,17,17),(0,81,134,20,17),(0,97,179,18,16),(0,106,221,10,10),(0,103,245,.4,.4)],1,True)
C=armor
for s in [-1,1]:
    B='UpperArm'+side(s)
    # Casquete oblicuo con borde de plata
    def shell(n,rows,c):
        rings=[]
        for u,r in rows:
            rings.append([(s*(109+.8*u+.6*r*cos(a)),r*sin(a),155-.6*u+.8*r*cos(a)) for a in [2*pi*j/16 for j in range(16)]])
        return bridge(n,rings,c)
    shell('Hombrera', [(-38,43),(-32,51),(-20,55),(1,56),(18,51),(31,41),(37,34),(41,26),(44,13)],lambda i,j:'plum' if i<1 else 'purple' if i<5 else 'violet')
    shell('Filete exterior',[(30,43),(32,42),(37,36),(38,33)],lambda i,j:['metal','trim','pearl'][i])
    shell('Canto de plata',[(-39,46),(-37,51),(-30,55),(-27,54)],lambda i,j:['metal','trim','pearl'][i])
    shell('Canto interior',[(-42,42),(-39,48),(-37,48)],'plum')
    for offset in [-1,1]:
        # Medallón sobre la cara anterior y la posterior
        y=offset*53
        disc('Medallón',120,y-2,139,19,19,'metal',s,14,9)
        disc('Medallón | aro',120,y+offset*3-2,139,16.6,16.6,'trim',s,14,5)
        disc('Medallón | núcleo',120,y+offset*6-2,139,11,11,'plum',s,12,5)
        oval('Amatista',120,y+offset*8,139,8,4,8,'violet',s,8)
C=neck;B='Torso'
line('Cordón',[(-47,1,112),(-45,-31,119),(-37,-54,132),(-25,-61,140),(0,-64,146),(25,-61,140),(37,-54,132),(45,-31,119),(47,1,112)],3.2,'coal')
for s in [-1,1]:
    line('Engaste de plata',[(45,-31,119),(42,-44,126),(38,-53,132)],4,'trim',s)
for s in [-1,0,1]:
    x=abs(s)*25;y=-66+abs(s)*2;z=144-abs(s)*5
    line('Colmillo de zafiro',[(x,y,z-5),(x,y-2,z-2),(x+abs(s),y-3,z+6),(x+abs(s),y-3,z+17),(x-abs(s),y-2,z+26),(x-4*abs(s),y+1,z+34)],[(2,2),(5,5),(5.8,6),(4.5,5),(2.8,3),(.3,.3)],lambda i,j:['sea','deep','deep','deep','sea','ice','sea','sea'][j],s or 1)
C=legs
for s in [-1,1]:
    B='Thigh'+side(s)
    loft('Muslo',[(303,53,0,38,36),(345,56,0,42,38),(411,60,0,33,33)],'warm',s)
    # Pantalón de piel con dobladillo dentado
    rings=[]
    for i,(x,z,w,d) in enumerate([(52,297,49,41),(56,340,55,46),(61,410,55,49),(62,451,55,49)]):
        rings.append([(s*(x+w*math.copysign(abs(cos(a))**.61,cos(a))),d*math.copysign(abs(sin(a))**.61,sin(a)),z+((j%2)*15-8-(j%5)*2 if i==3 else 0)) for j,a in enumerate([2*pi*j/36 for j in range(36)])])
    rings.append([(x*.96,y*.93,z-1) for x,y,z in rings[-1]])
    rings.append([(x*.97,y*.95,423) for x,y,z in rings[-1]])
    bridge('Calzón de piel',rings,lambda i,j:'pants' if i!=2 else 'hem')
    B='Shin'+side(s)
    loft('Pantorrilla',[(396,61,0,34,34),(438,62,0,35,34),(484,64,0,30,30),(514,64,0,30,30)],'skin',s)
    block('Tobillera',64,0,487,69,68,19,'coal',s,2)
    B='Foot'+side(s)
    block('Suela',66,-17,534,86,116,12,'black',s,2)
    block('Ribete',66,-17,529,85,115,5,'leather',s,1)
    loft('Pie',[(492,64,0,29,28),(505,65,-6,33,38),(517,66,-12,37,46),(528,66,-13,38,49)],'light',s)
    for i in range(5):
        block('Dedo',38+i*14,-61+i*2,522,17-i*.92,24,15-i*.65,'light',s,3)
    for j in [1,-1]:
        line('Tira cruzada',[(66+37*j,-30,530),(66+34*j,-40,515),(66+22*j,-42,506),(66-23*j,-31,494),(66-30*j,-20,493)],(5,6),'coal',s,6)
    line('Tira del talón',[(30,-8,531),(32,-4,511),(36,7,494)],6,'coal',s,6)
C=silk;B='Pelvis'
loft('Faja',[(257,0,1,73,40),(263,0,1,83,46),(290,0,1,91,49),(306,0,1,87,50)],'fold')
loft('Cadera',[(291,0,0,80,43),(323,0,0,97,44),(353,0,0,92,42)],'pants')
for s in [-1,1]:
    B='Drape'+side(s)
    loft('Paño lateral',[(272,68,0,17,40),(301,74,0,26,48),(333,88,0,27,51),(366,98,0,29,53),(401,110,0,26,53),(430,118,0,24,44),(443,119,0,17,31)],'fold',s,t=.38)
    # Pliegues acanalados que envuelven ambos lados
    for q in [-1,1]:
        for i,rows in enumerate([
        [(47,40,292,14),(77,51,326,23),(101,55,369,26),(119,51,402,29),(133,37,430,28),(134,-2,427,23)],
        [(26,47,266,7),(50,58,302,16),(76,63,333,18),(106,63,353,21),(123,50,367,21),(125,23,375,19),(124,-2,374,20)],
        [(15,48,261,4),(34,56,270,10),(55,60,286,13),(80,58,298,13),(97,47,310,14),(102,20,318,13),(103,-2,319,14)],
        [(18,43,259,3),(42,49,261,6),(66,47,265,8),(80,33,270,9),(85,14,272,8),(85,-2,273,10)]
        ]):
            rings=[]
            for j,(x,y,z,r) in enumerate(rows):
                angle=min(1,max(0,(j-len(rows)+3)/2))*pi/2
                u=Vector((-.74*cos(angle),0,.74)).normalized()*(1+.54*sin(angle))
                v=Vector((sin(angle),q*cos(angle),0))*(1+.5*sin(angle))
                rings.append([P(s,Vector((x,q*y,z))+u*(r*a)+v*(r*b)) for a,b in [(-1,0),(-.7,.33),(-.35,.41),(.05,.29),(.55,.51),(1,.12),(.88,-.34),(-.7,-.4)]])
            bridge('Pliegue %d'%i,rings,lambda a,b:['fold','cloth','fold','cloth','pearl','crease','crease','fold'][b])
C=belt;B='Pelvis'
loft('Cinturón',[(267,0,0,69,51),(275,0,0,76,55),(300,0,0,79,55),(306,0,0,76,51)],'leather')
block('Hebilla | base',0,-59,282,51,12,43,'darkgold',1,3)
block('Hebilla | oro',0,-65,282,46,7,38,'brass',1,2)
for s in [-1,1]:
    for t in [-1,1]:
        x=15;z=282+11*t
        disc('Voluta',x,-70,z,7,7,'gold',s,10)
        arc('Espiral',x,-72,z,4,4,1.15,'darkgold',s,-.6,4.5,9)
    for z in [269,295]:oval('Remache',0,-72,z,4,3,4,'gold',s,8) if s==1 else None
disc('Sello',0,-73,282,11,11,'darkgold')
disc('Sello interior',0,-75,282,9,9,'gold')
oval('Relieve',0,-77,282,5,3,5,'shine',1,8)
B='Tabard'
loft('Tabardo frontal',[(298,0,-53,41,4),(321,0,-58,44,4),(388,0,-61,48,4),(408,0,-62,48,4),(415,0,-62,44,4)],'purple',t=.08)
loft('Bordado inferior',[(406,0,-62,48.6,4.6),(412,0,-62,48,4.6),(415,0,-62,45,4.6)],'gold',t=.09)
loft('Tabardo trasero',[(297,0,53,37,4),(392,0,57,38,4),(410,0,58,37,4)],'purple')
block('Bordado posterior',0,58,410,74,9,7,'gold',1,1)
for s in [-1,1]:
    for z,w in [(340,15),(356,19),(369,23)]:
        line('Filigrana',[(0,-67,z-6),(w*.51,-67,z-4),(w,-67,z),(w*.51,-67,z+5),(0,-67,z+7)],1.15,'gold',s,5)
        plate('Rombo',[(w,z),(w+3,z-3),(w+6,z),(w+3,z+3)],-69,2,'gold',s)
    plate('Ornamento',[(0,332),(6,338),(3,346),(8,356),(4,365),(0,370)],-68,2,'gold',s)
    plate('Extremo del ojo',[(0,362),(19,366),(31,376),(36,381),(30,386),(15,394),(0,397),(0,393),(15,390),(26,381),(15,371),(0,367)],-68,3,'gold',s)
    disc('Perla',33,-69,381,4,5,'gold',s,8)
disc('Ojo de la bestia',0,-69,380,21,12,'gold',1,16)
disc('Ojo | contorno',0,-70,380,12,10,'plum')
disc('Ojo | centro',0,-71,380,9,8,'gold')
disc('Ojo | pupila',0,-72,380,4,4,'brass')
plate('Punta',[(0,391),(6,397),(0,403),(-6,397)],-69,3,'gold')
# Escala de diseño exacta de 10 studs
height=max(v.co.z for ob in sc.objects for v in ob.data.vertices)
for ob in sc.objects:
    for v in ob.data.vertices:v.co*=10/height
sc.render.engine='CYCLES'
sc.cycles.samples=4
sc.cycles.use_denoising=True
sc.cycles.max_bounces=1
sc.render.film_transparent=True
sc.view_settings.view_transform='Standard'
sc.render.resolution_percentage=100
sc.world=bpy.data.worlds.new('Ambiente')
sc.world.use_nodes=True
next(n for n in sc.world.node_tree.nodes if n.type=='BACKGROUND').inputs[0].default_value=(.48,.44,.5,1)
def look(o,loc,target):
    o.location=loc
    o.rotation_euler=(Vector(target)-Vector(loc)).to_track_quat('-Z','Y').to_euler()
def preview():
    for j,(loc,power,size,col) in enumerate([((-5,-9,14),930,7,(1,.89,.77)),((6,-8,9),510,6,(.76,.84,1)),((2,6,12),790,5,(1,.91,.8))]):
        d=bpy.data.lights.new('Estudio','AREA')
        d.energy=power;d.size=size;d.color=col
        o=bpy.data.objects.new(d.name,d);sc.collection.objects.link(o);look(o,loc,(0,0,5))
    cam=bpy.data.cameras.new('Vista')
    cam.type='ORTHO';cam.clip_end=3000
    o=bpy.data.objects.new(cam.name,cam);sc.collection.objects.link(o);sc.camera=o
    for name,direction,scale,point in [('Frente',(0,-1,0),11,(0,0,5)),('Rostro',(0,-1,0),2.6,(0,0,9)),('Espalda',(0,1,0),11,(0,0,5)),('Perfil',(1,0,0),11,(0,0,5)),('TresCuartos',(.58,-1,.19),11,(0,0,5)),('Detalle',(.5,-1,.05),3,(0,0,8.9)),('Isometrica',(42,-42,58),12,(0,0,5))]:
        if name not in args:continue
        cam.ortho_scale=scale
        look(o,Vector(point)+Vector(direction)*18,point)
        sc.render.resolution_x=sc.render.resolution_y=1100 if 'final' in args else 760
        sc.render.filepath=str(out/(name+'.png'))
        bpy.ops.render.render(write_still=True)
if 'glb' in args:
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete()
    bpy.ops.import_scene.gltf(filepath=str(out/'Vetto.glb'),disable_bone_shape=True)
    im=next(i for i in bpy.data.images if i.name.startswith('Vetto_Albedo'))
    print('ALBEDO',list(im.pixels[0:4]),flush=True)
    assert abs(im.pixels[0]-199/255)<.005
if 'save' not in args:preview()
def save():
    pieces=list(sc.objects)
    data=bpy.data.armatures.new('Vetto')
    rig=bpy.data.objects.new('Vetto',data)
    sk.objects.link(rig)
    bpy.context.view_layer.objects.active=rig
    rig.select_set(True)
    data.display_type='STICK'
    rig.show_in_front=True
    bpy.ops.object.mode_set(mode='EDIT')
    def bone(n,a,b,p=None):
        e=data.edit_bones.new(n)
        e.head=W(a)*10/height;e.tail=W(b)*10/height
        if p:e.parent=data.edit_bones[p]
    bone('Root',(0,0,540),(0,0,490))
    bone('Pelvis',(0,0,306),(0,0,266),'Root')
    bone('Torso',(0,0,266),(0,0,128),'Pelvis')
    bone('Head',(0,0,122),(0,0,40),'Torso')
    bone('Mane',(0,38,66),(0,80,251),'Head')
    bone('Tabard',(0,-54,299),(0,-63,409),'Pelvis')
    for s in [-1,1]:
        t=side(s)
        bone('Mane'+t,(36*s,37,76),(84*s,51,250),'Mane')
        bone('Drape'+t,(62*s,0,268),(120*s,0,423),'Pelvis')
        bone('UpperArm'+t,(91*s,0,170),(153*s,0,170),'Torso')
        bone('Forearm'+t,(153*s,0,170),(197*s,0,170),'UpperArm'+t)
        bone('Hand'+t,(197*s,0,170),(234*s,0,170),'Forearm'+t)
        bone('Thigh'+t,(55*s,0,307),(61*s,0,409),'Pelvis')
        bone('Shin'+t,(61*s,0,409),(64*s,0,494),'Thigh'+t)
        bone('Foot'+t,(64*s,0,494),(64*s,-62,526),'Shin'+t)
    bpy.ops.object.mode_set(mode='OBJECT')
    rig.select_set(False)
    from mathutils.kdtree import KDTree
    verts=[v.co.copy() for ob in pieces for v in ob.data.vertices]
    tree=KDTree(len(verts))
    for j,v in enumerate(verts):tree.insert(v,j)
    tree.balance()
    error=max(tree.find((-v.x,v.y,v.z))[2] for v in verts)
    print('SIMETRIA',error,flush=True)
    assert error<.0001
    for ob in pieces:
        name=ob['joint']
        assert name in data.bones
        vs=ob.data.vertices
        pivot=sum((v.co for v in vs),Vector())/len(vs)
        for v in vs:v.co-=pivot
        ob.location=pivot
        ob.parent=rig
        ob.vertex_groups.new(name=name).add(list(range(len(vs))),1,'REPLACE')
        ob.modifiers.new('Vetto','ARMATURE').object=rig
        ob.data.update()
    for a in bpy.context.screen.areas:
        if a.type=='VIEW_3D':
            sp=a.spaces.active
            sp.overlay.show_overlays=False
            sp.shading.type='SOLID';sp.shading.color_type='MATERIAL'
            sp.shading.show_cavity=True;sp.shading.cavity_type='WORLD'
            sp.shading.curvature_ridge_factor=.6;sp.shading.curvature_valley_factor=.65
            sp.shading.show_specular_highlight=False
            sp.region_3d.view_rotation=Quaternion((1,0,0),pi/2)
            sp.region_3d.view_location=(0,0,5)
            sp.region_3d.view_distance=15
            sp.region_3d.view_perspective='ORTHO'
    rig.select_set(True)
    bpy.context.view_layer.update()
    # Prueba de giro y retorno a la pose de reposo
    test=next(o for o in pieces if o['joint']=='Hand.L')
    def point():
        deps=bpy.context.evaluated_depsgraph_get()
        ob=test.evaluated_get(deps)
        return ob.matrix_world@ob.data.vertices[0].co
    before=point()
    joint=rig.pose.bones['UpperArm.L']
    joint.rotation_quaternion=Quaternion((1,0,0),.6)
    bpy.context.view_layer.update()
    assert (point()-before).length>.5
    joint.rotation_quaternion=Quaternion()
    bpy.context.view_layer.update()
    assert (point()-before).length<.0001
    print('PIEZAS',len(pieces),'HUESOS',len(data.bones),'TRIANGULOS',sum(len(o.data.loop_triangles) for o in pieces),flush=True)
    rig['editable_meshes']=len(pieces)
    bpy.ops.wm.save_as_mainfile(filepath=str(out/'Vetto.blend'),compress=True)
    # Una textura de paleta incrustada para reducir las llamadas de dibujo
    import numpy as np
    tile=32
    pixels=np.ones((8,8,4),dtype=np.float32)
    for j,h in enumerate(colors.values()):pixels[j//8,j%8,:3]=[int(h[k:k+2],16)/255 for k in (0,2,4)]
    im=bpy.data.images.new('Vetto_Albedo',width=256,height=256,alpha=False)
    im.pixels.foreach_set(pixels.repeat(tile,0).repeat(tile,1).ravel())
    im.update();im.pack()
    mat=bpy.data.materials.new('Vetto_Atlas')
    mat.use_nodes=True
    nodes=mat.node_tree.nodes
    tex=nodes.new('ShaderNodeTexImage');tex.image=im
    bs=next(n for n in nodes if n.type=='BSDF_PRINCIPLED')
    bs.inputs['Roughness'].default_value=.64
    mat.node_tree.links.new(tex.outputs[0],bs.inputs['Base Color'])
    groups={}
    for ob in pieces:
        me=ob.data
        uv=me.uv_layers.new(name='Palette')
        for poly in me.polygons:
            idx=list(mats).index(me.materials[poly.material_index].name)
            for i,j in enumerate(poly.loop_indices):
                a=2*pi*i/len(poly.loop_indices)
                uv.data[j].uv=((idx%8+.5+.21*cos(a))/8,(idx//8+.5+.21*sin(a))/8)
            poly.material_index=0
        me.materials.clear();me.materials.append(mat)
        name=ob['joint']
        c=ob.users_collection[0]
        if c==armor:name='Pauldron'+name[-2:]
        elif c==neck:name='Necklace'
        elif c==mane:name='Hair'
        elif c==belt:name='Regalia'
        elif c==silk:name='Drapery'
        elif c==face:name='Face'
        elif c==legs:name='Leg'+name[-2:]
        elif name!='Torso':name='Arm'+name[-2:]
        groups.setdefault(name,[]).append(ob)
    for n,obs in groups.items():
        bpy.ops.object.select_all(action='DESELECT')
        for ob in obs:ob.select_set(True)
        bpy.context.view_layer.objects.active=obs[0]
        if len(obs)>1:bpy.ops.object.join()
        ob=obs[0];ob.name=n;ob.data.name=n
        print(n,len(ob.data.loop_triangles),flush=True)
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.export_scene.gltf(filepath=str(out/'Vetto.glb'),export_format='GLB',export_animations=False,export_skins=True,export_yup=True,export_materials='EXPORT')
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(out/'Vetto.glb'),disable_bone_shape=True)
    objs=list(bpy.context.scene.objects)
    meshes=[o for o in objs if o.type=='MESH']
    assert len(meshes)==len(groups)
    assert len(next(o for o in objs if o.type=='ARMATURE').data.bones)==22
    assert all(len(v.groups)==1 for o in meshes for v in o.data.vertices)
    assert all(o.data.uv_layers and len(o.data.materials)==1 for o in meshes)
    positions=[o.matrix_world@v.co for o in meshes for v in o.data.vertices]
    assert abs(max(v.z for v in positions)-10)<.0001 and abs(min(v.z for v in positions))<.0001
    assert all(o.modifiers and o.modifiers[0].type=='ARMATURE' for o in meshes)
    print('GLB VERIFICADO',len(meshes),len(positions),min(v.z for v in positions),max(v.z for v in positions),flush=True)
if 'save' in args:save()
