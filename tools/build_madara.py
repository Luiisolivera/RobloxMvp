"""Genera el modelo editable, el rig rígido y los archivos de intercambio. Blender 5.3 -b -t 8 -P tools/build_madara.py"""
import bpy, bmesh, sys, math
from mathutils import Vector
from math import pi, sin, cos, sqrt, radians, atan2
from pathlib import Path
from collections import defaultdict
assert bpy.app.background
out = Path(__file__).resolve().parents[1]/'art/Personajes/Madara'
out.mkdir(exist_ok=True,parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
sc.view_settings.view_transform='Standard'
bpy.context.preferences.filepaths.save_version=0
draft='draft' in sys.argv
U=10/535
def world(v):return Vector((v[0],v[1],541-v[2]))*U
# Coordenadas de la lámina, eje de profundidad positivo hacia la espalda.
ink='0d0913'; shade='13111b'; black='1c1923'; silk='26232f'; fold='322e3b'; stitch='494451'
blood='5b0d1d'; rim='380c1a'; red='9d1729'; ruby='bf2032'; scar='db3744'; shine='f96360'
iron='28202d'; steel='655866'; skin='ecb89f'; tan='c88774'; blush='a75a50'; pale='ffd2af'
hair='1b192c'; midnight='111022'; indigo='28263e'; glint='393650'
rope='70507c'; braid='9370a0'; plum='432e52'; cord='2b1e37'
mats={}; batches=defaultdict(lambda:[[],[],[]])
bones={'Root':((0,0,312),(0,0,288),None),'Spine':((0,0,288),(0,0,167),'Root'),
       'Head':((0,0,167),(0,0,74),'Spine'),'Mane':((0,52,145),(0,86,343),'Spine'),
       'Mantle':((0,36,307),(0,71,463),'Root')}
def part(group,name,bone):
    global current
    current=(group,name,bone)
def mat(c):
    if c not in mats:
        m=bpy.data.materials.new('Pigment '+c)
        m.use_nodes=True
        rgb=tuple(((v/255+.055)/1.055)**2.4 if v>10 else v/3294.6 for v in bytes.fromhex(c))+(1,)
        m.diffuse_color=rgb
        p=next(n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
        p.inputs['Base Color'].default_value=rgb
        p.inputs['Roughness'].default_value=.68 if c in (red,ruby,scar) else .9
        p.inputs['Specular IOR Level'].default_value=.055 if c in (ruby,scar,red,steel) else .013
        mats[c]=m
    return mats[c]
def mesh(v,f,c):
    a,b,d=batches[current]
    n=len(a);a.extend([world(p) for p in v])
    b.extend([tuple(i+n for i in face) for face in f])
    d.extend(c if type(c)==list else [c]*len(f))
    assert len(d)==len(b),current
def loft(rings,c,ends=None):
    n=len(rings[0]); fs=[]; colors=[]
    for j in range(len(rings)-1):
        for i in range(n):
            a=j*n+i;b=j*n+(i+1)%n
            fs.append((a,b,b+n,a+n))
            colors.append(c(j,i) if callable(c) else c)
    if ends is None:ends=[colors[0],colors[-1]]
    fs.extend([tuple(range(n))[::-1],tuple(range(len(rings)*n-n,len(rings)*n))])
    mesh([p for row in rings for p in row],fs,colors+list(ends))
def rect(w,d,r):
    return [(-w+r,-d),(w-r,-d),(w,-d+r),(w,d-r),(w-r,d),(-w+r,d),(-w,d-r),(-w,-d+r)]
def body(rows,c,ends=None):
    loft([[(x+u,y+v,z) for u,v in rect(w,d,r)] for x,y,z,w,d,r in rows],c,ends)
def block(x,y,z,w,d,h,r,c,edge=None):
    b=min(r*.55,h*.22)
    body([(x,y,z+t,w/2-k,d/2-k,r-k*.55) for t,k in [(-h/2,b),(-h/2+b,0),(h/2-b,0),(h/2,b)]],
         lambda j,i:c if j==1 or not edge else edge,[c,c])
def tube(path,r,c,n=6):
    # Transporte del marco para evitar torsiones de las secciones.
    points=list(map(Vector,path)); rings=[];u=None
    for i,p in enumerate(points):
        axis=(points[min(i+1,len(points)-1)]-points[max(i-1,0)]).normalized()
        if u is None:u=axis.orthogonal().normalized()
        v=axis.cross(u).normalized();u=v.cross(axis).normalized()
        rad=r[i] if type(r)==list else r
        rings.append([p+rad*(cos(a*2*pi/n)*u+sin(a*2*pi/n)*v) for a in range(n)])
    loft(rings,c)
def patch(points,c,d=.65):
    loft([points,[(x,y+d,z) for x,y,z in points]],c)
def oval(x,y,z,w,h,c,n=12,d=.65):
    patch([(x+w*cos(2*pi*i/n),y,z+h*sin(2*pi*i/n)) for i in range(n)],c,d)
def line(xz,y,c,d=.6):patch([(x,y,z) for x,z in xz],c,d)
def pin(p,axis,r=2):
    p=Vector(p);a=Vector(axis).normalized()
    tube([p-a*.8,p+a*.7,p+a*1.35],[r,r,r*.73],lambda j,i:ink if not j else steel,6)
    tube([p+a*1.3,p+a*1.6],r*.62,iron,5)
# Torso, cuello alto y peto laminado
part('01 • Underlayer','Obsidian | Haori','Spine')
body([(0,0,147,53,33,15),(0,0,167,78,45,16),(0,0,224,66,43,14),(0,0,268,73,45,13),
      (0,0,287,77,46,13),(0,0,308,69,40,12)],lambda j,i:[black,silk,black,shade,black,shade,black,silk][i])
part('01 • Underlayer','High collar','Spine')
def collar(t,w,d):
    return [(w*sin(a*pi/12),-d*cos(a*pi/12)-6,t+7*cos(a*pi/12)-4*abs(sin(a*pi/6))) for a in range(24)]
loft([collar(*row) for row in [(181,50,41),(166,56,53),(133,61,58),(130,61,58),(130,56,54),(166,50,49)]],
     lambda j,i:[shade,black if i not in [0,23] else silk,stitch,shade,ink][j],[shade,ink])
part('02 • Lacquer','Do | Underplate','Spine')
block(0,-45,228,67,14,111,5,rim,ink)
for s in (-1,1):
    part('01 • Underlayer','Lapel '+str(s),'Spine')
    patch([(s*x,y,z) for x,y,z in [(35,-51,163),(62,-42,159),(49,-51,240),(78,-35,285),(61,-45,281),(34,-52,237)]],silk,5)
    for i in range(2):
        line([(s*x,z) for x,z in [(39+i*5,224),(48+i*4,253),(60+i*5,271),(48+i*4,260)]],-52,black)
    tube([(s*31,-52,173),(s*30,-56,232),(s*39,-57,278)],3,blood)
    tube([(s*30,-55,178),(s*29,-59,227),(s*37,-60,272)],.9,scar,4)
for k,(top,bot,w,col) in enumerate([(177,201,27,black),(199,227,28,silk),(223,259,35,red),(254,285,39,'851325')]):
    part('02 • Lacquer',f'Do | Lamella {k+1:02}','Spine')
    def breast(t,b,offset):
        pts=[]
        for q in [-1,1]:
            for f in ([-1,-.78,0,.78,1] if q==-1 else [1,.78,0,-.78,-1]):
                pts.append(((w-3+4*t-b)*f,-54-k*1.8+q*3-4*t+7*abs(f)**2+offset,top+(bot-top)*t+3*abs(f)**2))
        return pts
    loft([breast(*a) for a in [(0,2,0),(.065,0,-1),(.15,0,0),(.91,0,0),(1,1,1)]],
         lambda j,i:[scar if k>=2 else ruby,blood,col if i in (1,2) else (red if k==2 else col),rim][j],[blood,rim])
    for s in (-1,1):
        x=s*(w-7)
        tube([(x-s*2,-55-k*2,top-3),(x,-60-k*2,top+3),(x+s,-59-k*2,top+12)],[2,1.8,1.7],ink,5)
        pin((x+s,-59-k*2,top+12),(0,-1,0),1.85)
        if k>1:
            tube([(s*(w-1),-58-k*2,top+7),(s*(w+1),-62-k*2,bot-1)],.72,ruby,4)
# Mangas de campana, guantes y hombreras curvadas en tres escamas
for s,side in ((1,'L'),(-1,'R')):
    arm='UpperArm.'+side; wrist='Forearm.'+side; hand='Hand.'+side
    bones[arm]=((s*63,0,205),(s*126,0,205),'Spine')
    bones[wrist]=((s*126,0,205),(s*173,0,205),arm)
    bones[hand]=((s*173,0,205),(s*207,0,205),wrist)
    part('01 • Underlayer','Sleeve | '+side,arm)
    def sleeve(x,t,b,d):
        return [(s*(x+max(0,v+(b-t)/2)*.065),u,(t+b)/2+v) for u,v in rect(d,(b-t)/2,11)]
    loft([sleeve(*a) for a in [(47,162,235,34),(79,161,251,41),(122,173,272,39),(147,169,288,42),(159,174,294,43),(161,181,290,38)]],
         lambda j,i:(blood if i in (3,4,5) else shade) if j==4 else [black,silk,black,shade,ink,black,silk,black][i],[black,ink])
    for q in (-1,1):
        def drape(poly,col):
            patch([(s*x,q*y,z) for x,y,z in poly],col,-q*3)
        drape([(90,43,194),(130,42,225),(148,44,173),(142,44,234),(153,44,273),(139,44,258)],silk)
        drape([(101,42,207),(139,44,251),(140,44,261),(123,43,250)],shade)
        drape([(143,44,263),(155,44,275),(154,44,259),(163,44.5,267),(164,44,291),(144,44,280)],blood)
        drape([(67,42,204),(100,42,244),(110,42,246),(90,44,222)],shade)
    part('01 • Underlayer','Kote | '+side,wrist)
    for x,w,d,col in [(151,43,69,black),(166,14,77,silk),(175,8,74,shade)]:
        block(s*x,0,206,w,d,d,min(w*.4,4),col,shade)
    part('03 • Anatomy','Fist | '+side,hand)
    block(s*188,0,206,37,58,68,6,skin,tan)
    part('02 • Lacquer','Sode | Lining '+side,arm)
    block(s*93,0,190,68,92,50,13,rim,ink)
    for k in range(3):
        part('02 • Lacquer',f'Sode | {side}{k+1}',arm)
        # Borde inferior de cada placa inclinado hacia el codo.
        x0=[45,70,95][k]
        def wing(t,r):
            a=[]
            for q in (0,1):
                for f,h in [(-1,41),(-.965,13),(-.7,3),(0,0),(.7,3),(.965,13),(1,41)][::1 if q==0 else -1]:
                    a.append((s*(x0+t*29-h*.27),f*(57-k*1.5+r-6*q),151+4*k+5*t+h-r+q*5))
            return a
        loft([wing(0,-1),wing(.05,1),wing(.11,0),wing(.91,0),wing(.96,1),wing(1,-1)],
             lambda j,i:[rim,scar,(ruby if i in (2,3) else red if k!=1 else 'ae1a2e'),blood,rim][j],[rim,rim])
        for q in [-1,1]:
            y=q*(57-k*1.5)
            z=183+4*k
            a=s*(x0-4)
            for dx in [0,17]:pin((a+s*dx,y,z+dx*.18),(0,q,0),2.3)
            tube([(a+s*16,y+q*1,z+4),(a+s*21,y+q*3,z+5),(a+s*25,y+q*1,z+6)],1.35,ink,5)
            if k==2 and side=='L':
                for m in [0,4]:
                    patch([(a+s*dx,y+q*1.2,z+dz+m) for dx,dz in [(8,-9),(17,-15),(15,-11)]],scar,-q*2)

# Pantalón dividido, vendas cruzadas y sandalias abiertas
for s,side in ((1,'L'),(-1,'R')):
    thigh='Thigh.'+side; shin='Shin.'+side; foot='Foot.'+side
    bones[thigh]=((s*46,0,309),(s*54,0,413),'Root')
    bones[shin]=((s*54,0,413),(s*57,0,509),thigh)
    bones[foot]=((s*57,0,509),(s*63,-54,524),shin)
    part('01 • Underlayer','Hakama | '+side,thigh)
    body([(s*x,0,z,w,d,r) for x,z,w,d,r in [(41,299,39,42,9),(45,365,42,42,8),(51,420,40,40,10),(54,459,43,41,8),(54,470,39,40,9),(54,474,34,33,6)]],
         lambda j,i:[black,silk,shade,black,black,silk,shade,silk][i] if j!=4 else shade)
    for x in (20,59):
        line([(s*x,379),(s*(x+12),447),(s*(x+24),463),(s*(x+6),457)],-42,silk)
    part('01 • Underlayer','Sarashi | '+side,shin)
    block(s*57,0,487,59,64,59,6,'d6caca')
    for j in range(4):
        def wrap(h):
            return [(s*57+x,y,470+9*j+h+(-1)**j*(x*.102+y*.038)) for x,y in rect(30+j*.65,33+j*.65,6)]
        loft([wrap(-5.5),wrap(-4.3),wrap(6)],lambda a,b:'93828a' if a==0 else ['ede4dc','dbd2d1','fff6ee','eae1de'][j])
    part('01 • Underlayer','Shinobi | '+side,foot)
    block(s*61,-11,534,79,107,14,8,shade,ink)
    block(s*60,3,517,73,70,35,7,black,shade)
    block(s*60,3,504,69,68,9,4,silk,shade)
    block(s*62,-35,521,73,38,22,7,black,shade)
    block(s*62,-45,516,71,13,11,5,silk)
    for j in range(5):
        block(s*(40+j*11.6),-55+j*.8,524,13-j*.57,17,13-j*.7,3.4,skin,tan)
    tube([(s*28,-42,519),(s*28,-53,526),(s*38,-57,530),(s*87,-57,530),(s*96,-49,525)],1.6,ink,5)
    part('04 • Coat','War mantle | '+side,'Mantle')
    # Superficie continua de la abertura frontal al pliegue central de la espalda
    start=[(7,-47),(14,-48),(31,-49),(43,-47),(58,-42),(66,-37),(71,-29),(75,-17),(76,-5),(75,12),(71,28),(58,41),(41,48),(30,49),(22,48),(12,50),(0,50)]
    end=[(81,-65,466),(94,-64,460),(115,-62,436),(123,-59,444),(135,-53,438),(147,-41,447),(159,-27,452),(174,-13,467),(186,8,487),(174,37,481),(168,60,508),(142,77,486),(112,94,461),(87,100,469),(76,101,459),(51,108,472),(7,105,478)]
    def skirt(t,depth,hem=0):
        row=[]
        for n,((x,y),(xx,yy,z)) in enumerate(zip(start,end)):
            dx=(xx-x)*t*(.76+.24*t)
            dy=(yy-y)*t
            rib=[0,0,3,-3,5,-5,3,-3,1,-7,2,-5,4,-3,0,4,0][n]*sin(t*pi*.84)
            a=n*pi/16
            row.append((s*(x+dx+sin(a)*(depth+rib)),y+dy-cos(a)*(depth+rib),299+(z-299)*t-hem))
        return row
    def hemrow(t,h):
        return skirt(t,0,h)+skirt(t,-4,h)[::-1]
    def weave(j,i):
        if i==33 or i==32:return rim
        if i>=16:return '200f1b' if j<3 else rim
        if j==3:return blood if i not in (4,9,11,13) else red
        if i==0:return red if j in (0,1) else blood
        return [red,black,shade,silk,shade,black,silk,black,shade,black,shade,black,silk,shade,silk,black][i]
    loft([hemrow(0,0),hemrow(.39,0),hemrow(.72,0),hemrow(1,3),hemrow(1,0)],weave,[shade,blood])
    tube([skirt(t,0)[0] for t in (0,.39,.72,1)],1.45,rim,4)
    for m in [0,1,2]:
        x=95+m*8;z=448-7*m
        line([(s*x,z),(s*(x-4),z-21+4*m),(s*(x+3),z-12),(s*(x+5),z-18),(s*(x+7),z-6)],-66+m*1.25,blood,3)
    part('02 • Lacquer','Kusazuri | '+side,thigh)
    for k in range(3):
        def hip(t,off):
            return [(s*(89+(k+t)*16+off-abs(f)*9-q*5-10*max(0,1-k-t)),f*(31+2*k),305+(k+t)*28+3*f*f) for q in [0,1] for f in [-1,-.72,0,.72,1][::1 if not q else -1]]
        loft([hip(0,0),hip(.08,1),hip(.9,2),hip(1,1)],lambda j,i:[scar,red if i in (1,2) else blood,rim][j],[rim,rim])
        for q in [-1,1]:
            x=s*(85+k*16); y=q*(21+k*2); z=313+k*28
            if k==0: continue
            tube([(x-s*3,y,z-10),(x+s*2,y,z-5),(x+s*3,y,z+3)],1.6,ink,5)
            pin((x+s*3,y,z+2),(s,0,0),2)
# Dos cordones de dos cabos y nudo central
part('05 • Kumihimo','Obi | Inner','Root')
body([(0,0,z,76,53,23) for z in (288,315)],cord)
for j in [0,1]:
    part('05 • Kumihimo',f'Obi | Braid {j+1}','Root')
    for b in (0,1):
        path=[]
        for i in range(109):
            a=2*pi*i/108; phase=18*a*(-1)**j+b*pi
            d=2.65*cos(phase)
            path.append(((86+d)*sin(a)*(1+.43*cos(a)**2),-(57+d)*cos(a)*(1+.49*sin(a)**2),296+j*13+2.85*sin(phase)+3*sin(a)**2))
        tube(path,4.6,lambda m,i: (rope if b else '805c8b') if i%3 else ('563762' if b else '694978'),5)
part('05 • Kumihimo','Obi | Agemaki knot','Root')
block(0,-63,302,24,21,28,7,plum)
for s in [-1,1]:
    tube([(s*8,-62,314),(s*7,-72,307),(-s*6,-73+s*2,295),(-s*8,-62,290)],5.7,rope,7)
    for b in [0,1]:
        points=[]
        for i in range(22):
            t=i/21;p=b*pi+t*7*pi
            points.append((s*(5+5*t)+2.35*sin(p),-63-12*t+2.4*cos(p),308+(62+s*11)*t))
        tube(points,4.6,rope if b else '805f91',5)
    block(s*10,-75,370+s*11,12,12,7,3,plum)
# Cabeza y rostro
part('03 • Anatomy','Jaw and ears','Head')
body([(0,-3,51,25,29,9),(0,-4,70,37,37,10),(0,-5,112,39,40,9),(0,-5,128,34,38,8),
      (0,-7,143,20,33,6),(0,-9,145,13,27,4)],lambda j,i:skin if i==0 else tan,[tan,tan])
for s in (-1,1):block(s*38,-5,112,9,15,24,4,tan)
part('03 • Anatomy','Profile | nose, lip and creases','Head')
mesh([(-4,-44,122),(0,-44.8,108),(4,-44,122),(0,-51,122),(0,-44,125)],[(0,1,3),(1,2,3),(0,3,4),(3,2,4),(0,4,2,1)],[tan,pale,blush,tan,skin])
line([(-8,132),(-4,130.5),(5,130.3),(10,132.2),(3,131.7),(-4,131.7)],-43.5,'542831',1.8)
line([(-4,134.3),(4,134.3),(1,135.4)],-42.7,blush)
for s in (-1,1):
    part('03 • Anatomy','Sharingan '+str(s),'Head')
    def eye(poly,y,col):line([(s*x,z) for x,z in poly],y,col,.5)
    eye([(3,105),(12,99),(31,95),(27,108),(19,111),(8,109)],-45.3,tan)
    eye([(6,106),(12,101),(29,98),(26,107),(22,109),(11,109)],-45.6,ink)
    eye([(8,106),(14,102),(27,100),(24,107),(20,108.4),(12,108.3)],-46,'fff3ea')
    for i,(r,c) in enumerate([(5.65,ink),(5.1,'f10c22'),(3.4,'650419'),(3.02,'ff2631'),(1.9,ink)]):
        oval(s*17.8,-46.35-i*.21,104.3,r,r,c,12,.26)
    for j in range(3):
        a=j*2*pi/3+.2
        x=s*17.8+3.5*cos(a);z=104.3+3.5*sin(a)
        oval(x,-47.25,z,.88,.88,ink,7,.28)
        line([(x-.7*cos(a),z-.7*sin(a)),(x+cos(a),z+sin(a)),(x-2.2*sin(a)+cos(a),z+2.2*cos(a)+sin(a))],-47.23,ink,.2)
    oval(s*20,-47.45,102.6,.83,.83,'ffffff',8,.4)
    eye([(5,106),(9,101.8),(18,98.8),(31,96),(26,103),(26.6,99.9),(17,101),(11,103)],-47.6,ink)
    eye([(4,102),(6,98.5),(27,89.7),(32,90.4),(14,98.8)],-47.5,ink)
    eye([(6,104),(4,109),(2,111)],-45.7,blush)
    eye([(27,108),(22,113),(26,110)],-45.6,blush)

# Mechones con quilla, secciones pentagonales y puntas cerradas
def lock(a,b,c,w,d,back=False,tint=0):
    p,q,r=map(Vector,(a,b,c))
    rings=[]
    flip=1 if back else -1
    for t,f in [(0,.42),(.34,1),(.7,.61),(1,.012)]:
        center=(1-t)**2*p+2*t*(1-t)*q+t*t*r
        direct=(1-t)*(q-p)+t*(r-q)
        u=Vector((direct.z,0,-direct.x)).normalized()
        v=Vector((0,flip,0))
        rings.append([center+u*(f*w*x)+v*(f*d*y) for x,y in [(-1,0),(-.22,1),(.85,.27),(1,0),(0,-.83)]])
    tones=[(indigo,hair),(hair,midnight),('222136','171627'),('302e47','222035')][tint]
    loft(rings,lambda j,i:([tones[0],tones[1],midnight,ink,midnight][i] if j else [glint if tint==3 else tones[0],tones[0],hair,midnight,midnight][i]),[midnight,ink])
part('06 • Mane','Crown | Core','Head')
body([(0,2,27,19,20,8),(0,0,42,42,39,18),(0,-1,66,56,48,17),(0,0,81,55,42,17),(0,6,124,52,43,15),(0,19,159,40,30,14)],hair)
part('06 • Mane','Nape | Core','Mane')
body([(0,36,72,36,21,13),(0,53,133,66,32,21),(0,70,202,71,27,22),(0,74,269,68,26,23),(0,79,324,46,20,15)],midnight)
for s in [-1,1]:
    part('06 • Mane','Nape | Outer '+str(s),'Mane')
    def fan(entries,y0,y1,y2,back=True):
        for i,(x,z,m,k,u,v,w) in enumerate(entries):
            lock((s*x,y0,z),(s*m,y1,k),(s*u,y2,v),w,w*.78,back,[2,0,1,2,1][i%5])
    fan([(25,65,72,95,97,126,14),(37,95,65,114,105,164,15),
         (42,118,70,145,95,206,18),(43,156,67,211,99,253,23),
         (50,188,79,242,115,288,20),(37,213,82,273,118,342,22),
         (37,244,68,288,97,356,22),(17,252,54,319,62,372,23)],43,65,73)
    fan([(23,122,62,182,96,231,20),(12,157,61,211,84,280,21),
         (25,197,68,256,79,309,24),(14,199,37,288,70,350,26),(8,220,37,306,30,387,25)],67,97,105)
    part('06 • Mane','Crown | Flare '+str(s),'Head')
    fan([(7,47,25,21,46,12,9),(9,43,41,26,69,32,9),(21,48,53,41,84,55,12),
         (25,61,64,62,92,91,13),(36,76,67,95,99,125,13),
         (40,95,66,127,104,168,14)],0,2,9,False)
    lock((s*47,-2,70),(s*59,8,104),(s*56,27,157),14,12,False,2)
    lock((s*46,20,72),(s*62,33,105),(s*66,51,159),14,13,True,1)
    fan([(6,51,15,31,43,20,11),(10,43,46,42,73,57,17),(23,54,58,60,72,95,14),
         (37,74,69,107,83,149,17),(36,85,58,110,70,162,18)],-12,-18,-23,False)
    fan([(0,44,22,20,41,11,9),(9,46,49,27,70,34,14),(22,56,51,46,84,60,12),
         (32,66,61,68,96,96,13),(35,80,65,117,95,151,21)],37,54,63)
    part('06 • Mane','Cascade | '+str(s),'Mane')
    fan([(20,85,53,111,80,174,23),(21,123,51,155,82,222,22),
         (6,149,39,211,55,276,25),(7,170,33,249,22,326,22),
         (18,119,30,179,29,238,24)],77,111,112)
    fan([(19,71,55,87,76,134,20),(6,60,42,100,52,172,21),
         (8,84,22,134,26,205,21)],64,98,118)
part('06 • Mane','Cascade | Spine','Mane')
for i,(z,u,h,dy,w) in enumerate([(199,-4,401,102,26),(162,9,341,116,23),(111,-5,275,125,26),(74,14,217,127,23),(51,-10,153,111,19)]):
    lock((0,dy-43,z),(u-10,dy+9,(z+h)*.5),(u,dy,h),w,16,True,[1,0,2,0,3][i])
part('06 • Mane','Crown | Crest','Head')
lock((-5,2,54),(-4,2,21),(12,8,6.1),13,11,False,0)
lock((14,17,51),(1,19,22),(-9,24,13),12,14,True,2)
for s in [-1,1]:
    lock((0,37,51),(s*11,62,34),(s*36,76,26),11,14,True,0)
    lock((s*5,38,54),(s*27,78,48),(s*56,92,72),15,13,True,3)
    lock((0,52,55),(s*27,88,54),(s*32,110,114),17,14,True,0)
part('06 • Mane','Fringe | Oblique','Head')
for i,(a,b,c,w,tint) in enumerate([
    ((-1,-22,44),(-41,-39,55),(-64,-40,107),18,0),
    ((-9,-29,53),(-44,-50,91),(-50,-52,161),17,1),
    ((12,-33,51),(-11,-51,69),(-29,-56,138),19,2),
    ((20,-35,52),(5,-53,83),(-13,-57,125),12,1),
    ((11,-32,44),(-29,-62,70),(-43,-64,143),17,0),
    ((17,-36,45),(3,-62,58),(-19,-67,108),12,2),
    ((9,-24,44),(43,-36,53),(60,-35,116),16,0),
    ((22,-30,58),(47,-41,80),(50,-45,156),14,1),
    ((13,-29,44),(37,-46,78),(38,-54,139),11,0),
    ((11,-37,43),(24,-50,59),(32,-57,94),11,2),
    ((15,-23,48),(5,-42,30),(-20,-45,29),8,0),
    ((10,-25,44),(-13,-41,39),(-46,-41,68),10,3)
]):
    lock(a,b,c,w,w*.65,False,tint)
# Generar piezas cerradas, orientar normales y preparar grupos de vértices.
objects=[];collections={};total=0
for (group,name,bone),(verts,faces,colors) in batches.items():
    if group not in collections:
        collections[group]=bpy.data.collections.new(group)
        sc.collection.children.link(collections[group])
    me=bpy.data.meshes.new(name)
    anchor=world(bones[bone][0])
    me.from_pydata([p-anchor for p in verts],[],faces)
    local=list(dict.fromkeys(colors))
    for c in local:me.materials.append(mat(c))
    for poly,c in zip(me.polygons,colors):poly.material_index=local.index(c)
    bm=bmesh.new();bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bad=sum(not e.is_manifold for e in bm.edges)
    if bad:print('OPEN',name,bad)
    bm.to_mesh(me);bm.free()
    me.update()
    obj=bpy.data.objects.new(name,me)
    collections[group].objects.link(obj)
    obj.location=anchor
    obj.vertex_groups.new(name=bone).add(list(range(len(verts))),1,'REPLACE')
    objects.append(obj)
    total+=sum(len(p.vertices)-2 for p in me.polygons)
print('PIECES',len(objects),'TRIS',total,'COLORS',len(mats),flush=True)
sc.world=bpy.data.worlds.new('Ambient')
sc.world.color=(.7,.68,.77)
sc.render.engine='CYCLES'
sc.cycles.samples=4 if draft else 12
sc.cycles.max_bounces=1
sc.cycles.use_denoising=True
sc.render.film_transparent=True
sc.render.image_settings.color_mode='RGBA'
sc.render.resolution_percentage=100
def preview():
    def light(name,xyz,power,size,color):
        data=bpy.data.lights.new(name,'AREA')
        data.energy=power;data.size=size;data.color=color
        ob=bpy.data.objects.new(name,data);sc.collection.objects.link(ob)
        ob.location=xyz;ob.rotation_euler=(Vector((0,0,5))-Vector(xyz)).to_track_quat('-Z','Y').to_euler()
    light('Key',(-5,-8,14),1080,6,(1,.91,.85))
    light('Softbox',(6,-8,8),620,5,(.82,.86,1))
    light('Rim',(-5,6,12),950,5,(.76,.80,1))
    light('Edge',(6,4,8),730,5,(1,.58,.59))
    light('Low bounce',(1,8,3),670,5,(.91,.9,1))
    cam=bpy.data.cameras.new('Inspection')
    ob=bpy.data.objects.new('Camera',cam);sc.collection.objects.link(ob)
    sc.camera=ob;cam.type='ORTHO'
    def render(name,az,el,w,h,d,z=5):
        a,t=radians(az),radians(el)
        ob.location=Vector((0,0,z))+25*Vector((sin(a)*cos(t),-cos(a)*cos(t),sin(t)))
        ob.rotation_euler=(pi/2-t,0,a)
        cam.ortho_scale=d
        sc.render.resolution_x=w;sc.render.resolution_y=h
        sc.render.filepath=str(out/(name+'.png'))
        bpy.ops.render.render(write_still=True)
    n=720 if draft else 1440
    if 'verify' in sys.argv:
        sc.cycles.samples=5
        render('GLB',18,5,720,840,10.7)
        return
    if 'sides' in sys.argv:
        sc.cycles.samples=7
        render('Side_L',90,0,int(.5*n),n,10.65)
        render('Side_R',-90,0,int(.5*n),n,10.65)
        render('ThreeQuarter',32,8,int(.84*n),n,10.75)
        return
    render('Front',0,0,int(.84*n),n,10.65)
    render('Back',180,0,int(.84*n),n,10.65)
    render('Side_L',90,0,int(.5*n),n,10.65)
    render('Portrait',6,1,n,n,3.35,8.26)
    render('ThreeQuarter',32,8,int(.84*n),n,10.75)
    render('Side_R',-90,0,int(.5*n),n,10.65)
if 'verify' in sys.argv:
    for ob in list(sc.objects):bpy.data.objects.remove(ob,do_unlink=True)
    bpy.ops.import_scene.gltf(filepath=str(out/'Madara.glb'),disable_bone_shape=True)
    preview()
elif draft or 'render' in sys.argv:
    preview()

def build():
    arm=bpy.data.armatures.new('Madara | T')
    rig=bpy.data.objects.new('Madara',arm)
    rig.show_in_front=True
    arm.display_type='STICK'
    sc.collection.objects.link(rig);bpy.context.view_layer.objects.active=rig
    bpy.ops.object.mode_set(mode='EDIT')
    for name,(p,q,parent) in bones.items():
        bone=arm.edit_bones.new(name)
        bone.head=world(p);bone.tail=world(q)
        if parent:bone.parent=arm.edit_bones[parent]
    bpy.ops.object.mode_set(mode='OBJECT')
    for obj in objects:
        obj.parent=rig
        mod=obj.modifiers.new('Pose','ARMATURE');mod.object=rig
        # Transición de la manga al antebrazo y de las perneras a las espinillas
        for prefix,child in [('Sleeve','Forearm'),('Hakama','Shin')]:
            if not obj.name.startswith(prefix):continue
            vg=obj.vertex_groups.new(name=child+'.'+obj.name[-1])
            for v in obj.data.vertices:
                p=v.co+obj.location
                f=(abs(p.x)/U-110)/35 if child=='Forearm' else (541-p.z/U-391)/50
                f=max(0.,min(1.,f))
                if f>0:
                    if f==1:obj.vertex_groups[0].remove([v.index])
                    else:obj.vertex_groups[0].add([v.index],1-f,'REPLACE')
                    vg.add([v.index],f,'REPLACE')
    # Paleta UV compartida para las copias de intercambio. Conservar las ranuras de color en el editable.
    import numpy as np
    pal=list(mats)
    size=512
    pixels=np.zeros((size,size,4),'f')
    pixels[:,:,3]=1
    for i,c in enumerate(pal):
        x=i%8*64;y=i//8*64
        pixels[y:y+64,x:x+64,:3]=np.array(list(bytes.fromhex(c)))/255.
    im=bpy.data.images.new('Madara_Albedo',width=size,height=size,alpha=False)
    im.pixels.foreach_set(pixels.ravel())
    im.filepath_raw=str(out/'Madara_Albedo.png')
    im.file_format='PNG';im.save();im.pack()
    atlas=bpy.data.materials.new('Madara | Sumi')
    atlas.use_nodes=True
    atlas.use_fake_user=True
    nodes=atlas.node_tree.nodes
    p=next(n for n in nodes if n.type=='BSDF_PRINCIPLED')
    tex=nodes.new('ShaderNodeTexImage');tex.image=im;tex.location=(-380,270)
    atlas.node_tree.links.new(tex.outputs[0],p.inputs['Base Color'])
    p.inputs['Roughness'].default_value=.87
    p.inputs['Specular IOR Level'].default_value=.015
    for obj in objects:
        data=obj.data
        uv=data.uv_layers.new(name='Palette')
        idx=[pal.index(m.name.split()[-1]) for m in data.materials]
        for face in data.polygons:
            tile=idx[face.material_index]
            center=face.center
            u=face.normal.orthogonal().normalized();v=face.normal.cross(u)
            vec=[data.vertices[k].co-center for k in face.vertices]
            span=max(x.length for x in vec)
            for co,n in zip(vec,face.loop_indices):
                uv.data[n].uv=((tile%8+.5+.32*co.dot(u)/span)/8,(tile//8+.5+.32*co.dot(v)/span)/8)
    sc['Design']='Madara Uchiha • 1 unidad = 1 stud de diseño • Frente −Y • T'
    sc['Controls']='Pose Mode • Root / Spine / Head / Mane / Mantle / L / R'
    sc['Palette']='UV de paleta compartida. Los materiales de color por pieza se conservan aquí.'
    sc.unit_settings.system='NONE'
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            sp=area.spaces.active
            sp.overlay.show_overlays=False
            sp.shading.type='SOLID';sp.shading.light='STUDIO'
            sp.shading.studio_light='paint.sl'
            sp.shading.color_type='MATERIAL'
            sp.shading.show_specular_highlight=False
            sp.shading.show_cavity=True
            sp.shading.cavity_type='WORLD'
            sp.shading.curvature_ridge_factor=.35
            sp.region_3d.view_perspective='ORTHO'
            sp.region_3d.view_rotation=Vector((0,1,0)).to_track_quat('-Z','Y')
            sp.region_3d.view_location=(0,0,5)
            sp.region_3d.view_distance=9.5
    bpy.context.view_layer.update()
    assert not [o for o in sc.objects if o.type not in ('MESH','ARMATURE')]
    bpy.ops.wm.save_as_mainfile(filepath=str(out/'Madara.blend'),compress=True)
    # Unir por familias sin perder pesos para reducir el número de mallas en el motor.
    for obj in objects:
        obj.data.materials.clear();obj.data.materials.append(atlas)
    for group,name in zip(sorted(collections),['Tunic','Armor','Body','Coat','Obi','Hair']):
        bpy.ops.object.select_all(action='DESELECT')
        group_objects=list(collections[group].objects)
        for ob in group_objects:ob.select_set(True)
        bpy.context.view_layer.objects.active=group_objects[0]
        bpy.ops.object.join()
        ob=group_objects[0];ob.name=name;ob.data.name=name
        bm=bmesh.new();bm.from_mesh(ob.data)
        bmesh.ops.triangulate(bm,faces=list(bm.faces))
        assert all(e.is_manifold for e in bm.edges),name
        tiny=[f for f in bm.faces if f.calc_area()<1.e-11]
        print(name,len(bm.faces),'degenerate',len(tiny),flush=True)
        assert not tiny
        bm.to_mesh(ob.data);bm.free()
        ob.data.update()
        assert all(abs(sum(g.weight for g in v.groups)-1)<.0001 for v in ob.data.vertices)
    bpy.ops.object.select_all(action='SELECT')
    bpy.context.view_layer.objects.active=rig
    bpy.ops.export_scene.gltf(filepath=str(out/'Madara.glb'),export_format='GLB',export_animations=False,
        export_skins=True,export_yup=True,export_image_format='AUTO',export_texcoords=True)
    bpy.ops.export_scene.fbx(filepath=str(out/'Madara.fbx'),object_types={'MESH','ARMATURE'},
        apply_unit_scale=True,apply_scale_options='FBX_SCALE_UNITS',add_leaf_bones=False,
        use_armature_deform_only=True,bake_anim=False,path_mode='COPY',embed_textures=True,
        axis_forward='-Z',axis_up='Y')
    for ext in ['glb','fbx']:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        path=str(out/('Madara.'+ext))
        if ext=='glb':bpy.ops.import_scene.gltf(filepath=path,disable_bone_shape=True)
        else:bpy.ops.import_scene.fbx(filepath=path,use_custom_normals=True)
        bpy.context.view_layer.update()
        scene=bpy.context.scene
        meshes=[o for o in scene.objects if o.type=='MESH']
        armature=next(o for o in scene.objects if o.type=='ARMATURE')
        pts=[o.matrix_world@v.co for o in meshes for v in o.data.vertices]
        count=sum(len(o.data.polygons) for o in meshes)
        missing=[(o.name,v.index) for o in meshes for v in o.data.vertices if abs(sum(g.weight for g in v.groups)-1)>.001]
        imgs=[n.image for o in meshes for m in o.data.materials for n in m.node_tree.nodes if n.type=='TEX_IMAGE' and n.image]
        print('CHECK',ext,len(meshes),'meshes',count,'triangles',len(armature.data.bones),'bones',
              'weights missing',len(missing),'image',[(x.name,tuple(x.size),bool(x.packed_file)) for x in set(imgs)],
              'bounds',[(min(v[i] for v in pts),max(v[i] for v in pts)) for i in range(3)],flush=True)
        assert len(meshes)==6 and count==total and len(armature.data.bones)==len(bones)
        assert imgs and imgs[0].size[0]==512 and not missing
        assert abs(max(v.z for v in pts)-10)<.01 and abs(min(v.z for v in pts))<.01
        assert all(any(m.type=='ARMATURE' and m.object==armature for m in o.modifiers) for o in meshes)
        def deformed():
            bpy.context.view_layer.update()
            deps=bpy.context.evaluated_depsgraph_get()
            return [ob.matrix_world@v.co for o in meshes for ob in [o.evaluated_get(deps)] for v in ob.data.vertices]
        neutral=deformed()
        assert max((x-y).length for x,y in zip(neutral,pts))<.001
        elbow=armature.pose.bones['Forearm.L']
        elbow.rotation_mode='XYZ'
        elbow.rotation_euler.x=.35
        bent=deformed()
        moved=sum((x-y).length>.01 for x,y in zip(neutral,bent))
        assert moved>10 and all(x.x>1.9 for x,y in zip(neutral,bent) if (x-y).length>.01)
        print('POSE OK',ext,moved,flush=True)
        elbow.rotation_euler.x=0
        bpy.context.view_layer.update()
if not draft and 'render' not in sys.argv and 'verify' not in sys.argv:
    build()
    if 'export' not in sys.argv:
        bpy.ops.wm.open_mainfile(filepath=str(out/'Madara.blend'))
        sc=bpy.context.scene
        preview()
