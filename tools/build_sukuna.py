"""Construye el modelo en un proceso de Blender independiente, con --factory-startup."""
import bpy, math, random, sys, os
from pathlib import Path
from math import sin, cos, pi, radians
from mathutils import Vector
import numpy as np
out=Path(__file__).resolve().parents[1]/'art'/'Sukuna'
args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
if not bpy.app.background: raise RuntimeError('Ejecutar en segundo plano')
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
sc.name='Sukuna'
sc.render.engine='CYCLES'
sc.cycles.samples=16
sc.cycles.use_denoising=False
sc.cycles.max_bounces=1
sc.cycles.transparent_max_bounces=32
sc.view_settings.view_transform='Standard'
sc.render.resolution_percentage=100
sc.render.image_settings.file_format='PNG'
sc.render.image_settings.color_mode='RGB'
sc.world=bpy.data.worlds.new('Medianoche')
sc.world.use_nodes=True
next(n for n in sc.world.node_tree.nodes if n.type=='BACKGROUND').inputs[0].default_value=(.001,.00035,.0025,1)
sc.render.film_transparent=False
sc.render.fps=24
sc.frame_end=120
ref=bpy.data.images.load(str(out/'Referencia.png'))
ref.pack()
random.seed(28)
def rgb(s):
    return tuple(((int(s[i:i+2],16)/255+.055)/1.055)**2.4 for i in (0,2,4))+(1,)
def W(p): return Vector((p[0]/100,p[1]/100,(636-p[2])/100))
def collection(name):
    c=bpy.data.collections.new(name)
    sc.collection.children.link(c)
    return c
body=collection('01   ·   Kimono')
head=collection('02   ·   Rostro y cabello')
acc=collection('03   ·   Corona')
vfx=collection('04   ·   Energía maldita')
studio=collection('05   ·   Cámaras')
ink=collection('06   ·   Contornos')
def empty(name,pt,parent=None):
    ob=bpy.data.objects.new(name,None)
    body.objects.link(ob)
    ob.empty_display_size=.13
    ob.parent=parent
    ob.location=W(pt)-(parent.matrix_world.translation if parent else Vector())
    bpy.context.view_layer.update()
    return ob
root=empty('Sukuna • pose T',(0,0,636))
torso=empty('Torso',(0,0,390),root)
neck=empty('Cabeza',(0,0,205),torso)
arms={s:empty('Brazo.'+('L' if s>0 else 'R'),(98*s,0,267),torso) for s in (-1,1)}
legs={s:empty('Pierna.'+('L' if s>0 else 'R'),(55*s,0,403),root) for s in (-1,1)}
fxroot=empty('Aura',(0,0,336),root)
cache={}
def node(nt,t,x,y):
    n=nt.nodes.new('ShaderNode'+t)
    n.location=(x,y)
    return n
def mat(c,im=None,power=1,outline=False):
    if isinstance(c,bpy.types.Material):return c
    if c in cache:return cache[c]
    m=bpy.data.materials.new(c)
    cache[c]=m
    m.use_nodes=True
    nt=m.node_tree
    nt.nodes.clear()
    o=node(nt,'OutputMaterial',600,0)
    em=node(nt,'Emission',100,0)
    em.inputs[1].default_value=power
    if im:
        tex=node(nt,'TexImage',-350,0)
        tex.image=im
        if im==ref:
            nt.links.new(tex.outputs[0],em.inputs[0])
        else:
            bw=node(nt,'RGBToBW',-125,260)
            ramp=node(nt,'ValToRGB',20,330)
            cr=ramp.color_ramp
            cr.elements.remove(cr.elements[1])
            cr.elements[0].color=(.003,.0001,.009,1)
            for pos,col in [(.045,'20023d'),(.12,'7017b5'),(.20,'b44af1'),(.32,'e58aff'),(.54,'f5c1ff'),(.78,'fff4ff')]:
                cr.elements.new(pos).color=rgb(col)
            nt.links.new(tex.outputs[0],bw.inputs[0])
            nt.links.new(bw.outputs[0],ramp.inputs[0])
            nt.links.new(ramp.outputs[0],em.inputs[0])
        m.diffuse_color=rgb('b5a2b9')
    else:
        m.diffuse_color=em.inputs[0].default_value=rgb(c[:6])
    surface=em.outputs[0]
    if outline or (im and im!=ref):
        mix=node(nt,'MixShader',380,0)
        tr=node(nt,'BsdfTransparent',100,-170)
        nt.links.new(tr.outputs[0],mix.inputs[1])
        nt.links.new(surface,mix.inputs[2])
        if outline:
            m.use_backface_culling=True
            g=node(nt,'NewGeometry',-240,280)
            nt.links.new(g.outputs['Backfacing'],mix.inputs[0])
            nt.links.new(surface,mix.inputs[1])
            nt.links.new(tr.outputs[0],mix.inputs[2])
        else:nt.links.new(tex.outputs[1],mix.inputs[0])
        surface=mix.outputs[0]
    nt.links.new(surface,o.inputs[0])
    return m
paint=mat('Seda y marcas • UV',ref)
black=mat('0d0719 · tinta',outline=True)
purple=mat('c044ff · filo',power=1.85,outline=True)
def geo(name,v,f,mats,par=None,group=None,uv=None,line=0,edge=black,origin=None):
    me=bpy.data.meshes.new(name)
    if origin is None:origin=sum(map(W,v),Vector())/len(v)
    me.from_pydata([W(p)-origin for p in v],[],f)
    ob=bpy.data.objects.new(name,me)
    (group or body).objects.link(ob)
    ob.parent=par
    ob.location=origin-(par.matrix_world.translation if par else Vector())
    if not isinstance(mats,list):mats=[mats]*len(f)
    ms={}
    for po,c in zip(me.polygons,mats):
        ma=mat(c)
        if ma not in ms:
            ms[ma]=len(ms)
            me.materials.append(ma)
        po.material_index=ms[ma]
    if uv:
        u=me.uv_layers.new()
        for i,po in enumerate(me.polygons):
            if i>=len(uv) or uv[i] is None: continue
            for l,(x,y) in zip(po.loop_indices,uv[i]):
                u.data[l].uv=(x/1254,1-y/1254)
    me.update()
    if line:
        shell=me.copy()
        shell.materials.clear()
        shell.materials.append(edge)
        normals=[p.normal.copy() for p in shell.vertices]
        for p,n in zip(shell.vertices,normals):p.co+=n*line/100
        shell.flip_normals()
        shell.update()
        outline=bpy.data.objects.new('Tinta · '+name,shell)
        (vfx if group==vfx else ink).objects.link(outline)
        outline.parent=ob
    return ob
# Cada hilera define altura, centro, semiancho, profundidad y bisel.
def garment(name,rows,p,front,back,sides,cap,par=torso,line=2.4,group=None):
    v=[];f=[];m=[];uv=[]
    for z,x,y,w,d,r in rows:
        v.extend([(x+a,y+b,z) for a,b in [(-w+r,-d),(w-r,-d),(w,-d+r),(w,d-r),(w-r,d),(-w+r,d),(-w,d-r),(-w,-d+r)]])
    for j in range(len(rows)-1):
        for i in range(8):
            a=j*8+i;b=j*8+(i+1)%8
            face=(a,a+8,b+8,b)
            f.append(face)
            mapping=front if i==0 else back if i==4 else None
            m.append(paint if mapping else (p if i in (0,4) else sides[(i-1)%len(sides)]))
            uv.append([mapping(*v[k]) for k in face] if mapping else None)
    j=len(v)-8
    f.extend([list(range(8)),list(reversed(range(j,j+8)))])
    m.extend([cap,p])
    if name.startswith('Rostro'):
        for j in range(len(rows)-1):
            for i in [1,2,5,6]:
                ix=j*8+i
                m[ix]=paint
                uv[ix]=[((94+(y+51)*.64) if i<4 else (521-(y+51)*.64),min(786,748+(z-127)*.736)) for x,y,z in [v[k] for k in f[ix]]]
    return geo(name,v,f,m,par,group,uv,line)
def F(x,y,z):return 338+x,z
def B(x,y,z):return 950-x*.92,z-3
silk=['ded1df','a795b2','c4b4ca','b5a5bc','dfd3e2','ab9bb8','eadfe6']
navy=['292341','110f27','32274d','16112b','292341','100d24','292342']
garment('Gi • cruce y solapa',[(220,0,0,84,44,8),(235,0,0,97,57,8),(311,0,0,94,57,6),(365,0,0,91,51,6)],'d2c1d1',lambda x,y,z:(338+x,min(359,max(z,234))),lambda x,y,z:(950-x*.90,min(348,max(z,238))),silk,'ded3e2')
garment('Obi • trenzado',[(360,0,0,96,56,6),(365,0,0,99,59,6),(401,0,0,99,59,6),(407,0,0,96,56,6)],'14102a',lambda x,y,z:(338+x,min(405,max(363,z))),lambda x,y,z:(950-.88*x,z-7),navy,'261f41',line=3)
for z in (363,383,404):
    garment('Ribete de seda',[(z-1,0,0,99.5,59.6,6),(z+1,0,0,99.5,59.6,6)],'0a071a',None,None,navy,'292248',line=0)
def scarf(name,pts):
    v=[];f=[];m=[];uv=[]
    n=32
    for z,w,d,dip in pts:
        for i in range(n):
            a=2*pi*i/n
            v.append((w*sin(a),-d*cos(a),z+dip*(1-abs(sin(a)))**1.5))
    for j in range(len(pts)-1):
        for i in range(n):
            a=n*j+i;b=n*j+(i+1)%n
            face=[a,a+n,b+n,b]
            f.append(face)
            front=cos(2*pi*(i+.5)/n)>0
            m.append('14112b' if abs(sin(2*pi*(i+.5)/n))>.97 else paint)
            uv.append([((338+x*.90) if front else (949-x*.81),max(191,min(z,251-abs(x)*.36 if front else 252-abs(x)*.32))) for x,y,z in [v[k] for k in face]])
    f.extend([list(range(n)),list(reversed(range(len(v)-n,len(v))))]);m.extend(['16132e','0b091b'])
    geo(name,v,f,m,torso,body,uv,2.8)
scarf('Cuello alto',[(184,77,64,9),(193,79,65,7),(216,74,60,7),(226,72,59,11)])
scarf('Cuello • vuelta',[(215,77,65,10),(223,84,69,15),(231,78,67,26),(237,64,60,25)])
for s in (-1,1):
    par=arms[s]
    # La manga se ensancha hacia la muñeca.
    v=[];f=[];uv=[];m=[]
    rows=[(93,241,316,44),(102,232,328,50),(151,228,360,52),(219,222,393,55),(225,223,392,54)]
    for x,t,b,d in rows:
        for y,z in [(-d+5,t),(d-5,t),(d,t+5),(d,316),(d-7,b),(0,b+3),(-d+7,b),(-d,316),(-d,t+5)]:
            v.append((s*(x-max(0,z-318)*.095),y,z))
    for j in range(len(rows)-1):
        for i in range(9):
            a=j*9+i;b=j*9+(i+1)%9
            face=[a,b,b+9,a+9][::-s]
            f.append(face)
            if i in (2,3,6,7):
                front=i>5
                def sleeve(k):
                    x,y,z=v[k]
                    xx=abs(x)
                    return (338+s*(xx-2),min(z,322+(xx-98)*.60-3)) if front else (950-s*(xx*.88+1),min(z+1,324+(xx-98)*.54-4))
                uv.append([sleeve(k) for k in face])
                m.append(paint)
            else:
                m.append(['ece3e9','e2d4e2','','','756589','5b506f','','','f7eaf1'][i])
                uv.append(None)
    f.extend([list(range(9))[::-s],list(range(36,45))[::s]])
    m.extend(['b6a4be','bbaac4'])
    geo('Sode • manga',v,f,m,par,body,uv,2.8)
    def arm(name,a,b,c,r=4,line=1.7):
        return garment(name,[(z,s*(a+b)/2,0,(b-a)/2-d,50-d,min(r,(b-a)/2-d-.1)) for z,d in [(224,3),(229,0),(320,0),(325,3)]],c,None,None,['ecd0d3','b985a1','c09aaa','be97a5','dbb4bc','b9889a','f2d7d8'] if c=='d3a9ae' else navy,'f6dada' if c=='d3a9ae' else '312947',par,line)
    arm('Puño',211,302 if s<0 else 296,'d3a9ae',7,3.4)
    for a,b in [(222,235),(246,259)]:
        ob=arm('Marca • muñeca',a,b,'131128',2,1.6)
        ob.scale.z=ob.scale.y=1.035
    par=legs[s]
    garment('Pantalón',[(410,s*46,0,39,39,6),(565,s*65,0,58,48,6),(615,s*68,0,62,49,6)],'111027',None,None,navy,'17132b',par,3)
    for z,h,w,c in [(589,22,61,'17142a'),(610,16,62,'3c2940'),(625,9,64,'161021')]:
        garment('Tabi y sandalia',[(z,s*69,-9,w-4,60,8),(z+4,s*69,-10,w,64,7),(z+h,s*69,-10,w,64,7)],c,lambda x,y,z:(338+x*1.035,min(z,631)),None,navy,'28203f',par,2.3)

# Hakama plisado, con abertura central y dobladillo irregular.
for s in [-1,1]:
    v=[];f=[];uv=[];m=[]
    for j,(z,w,d,gap) in enumerate([(406,95,53,0),(476,114,64,6),(547,139,76,10),(595,153,83,12)]):
        for i,(t,h) in enumerate([(0,1),(.18,1.02),(.34,.94),(.48,1.03),(.78,.88),(.94,.78),(1,.58),(1.025,.1),(.98,-.57),(.89,-.79),(.64,-.94),(.47,-.9),(.23,-1.02),(0,-1)]):
            x=s*(gap*(1 if i<5 else 0)+t*(w-(gap if i<5 else 0)))-13*(j/3)*(1-min(1,4*t))*(i<5)
            dz=([4,3,2,-4,-8,-11,-14,-12,-7,0,1,-1,3,0][i] if j==3 else 0)
            if i==0 and j==3:dz=2
            if s==-1 and i<3 and j==3:dz-=4
            v.append((x,-d*h,z+dz))
    for j in range(3):
        for i in range(13):
            a=j*14+i
            face=[a,a+14,a+15,a+1][::s]
            f.append(face)
            if i in (6,7,8):
                m.append(paint)
                uv.append([((139+y*.68 if s>0 else 473-y*.68),min(1107,964+(z-406)*.746)) for x,y,z in [v[k] for k in face]])
                continue
            m.append(paint)
            def skirt(k):
                x,y,z=v[k]
                if i<6:return (338+.938*x,max(410,min(z-2,589-10*(abs(x)/150)**4)))
                return (950-x*.775,max(405,min(z-5,587)))
            uv.append([skirt(k) for k in face])
    # Cerrar el canto del faldón.
    for j in range(3):
        k=j*14
        f.append([k+13,k+27,k+14,k][::s])
        m.append('4b405a')
    f.append(list(range(42,56))[::-s]);m.append('241934')
    geo('Hakama • pliegues',v,f,m,torso,body,uv,2.8)
garment('Hakama • panel interior',[(410,0,-24,27,19,3),(578,-17,-33,40,27,4)],'c4b5c7',None,None,silk,'90839f',line=1.6)
# El rostro conserva los trazos del original sobre una superficie curva.
skin=['ddb7b8','c49299','c798a3','c899a2','e1b7b8','c4939f','dfb1b3']
garment('Rostro • sellos',[(108,0,0,38,37,8),(125,0,0,53,48,11),(148,0,0,54,51,11),(169,0,0,53,50,10),(190,0,0,48,47,9),(201,0,0,37,42,8)],'c3929d',lambda x,y,z:(338+x*1.07,z),None,skin,'7d3c53',neck,2.2,head)
for s in [-1,1]:
    garment('Oreja',[(152,s*54,1,5,9,3),(158,s*55,0,9,12,3),(177,s*54,0,8,11,3),(183,s*53,0,5,7,3)],'c595a4',lambda x,y,z:(338+x,z),None,skin,'cd9eaf',neck,1.8,head)
def spike(name,a,b,c,d,pal,par=neck,group=head,line=2.05):
    # Base, centro del mechón, punta y eje transversal.
    a,b,c,d=map(Vector,(a,b,c,d))
    n=(c-a).cross(d).normalized()
    v=[a,b-d,b+n*d.length*.57,b+d,b-n*d.length*.57,c]
    faces=[(0,2,1),(0,3,2),(0,4,3),(0,1,4),(5,1,2),(5,2,3),(5,3,4),(5,4,1)]
    if group==head:
        # Orientar los mechones exteriores al dibujo de la nuca.
        if name!='Remolino' and b.y>14:
            u=[[(950-q.x*.81,max(100+.25*abs(q.x),min(174,q.z))) for q in [v[i] for i in face]] for face in faces]
            return geo(name,v,faces,paint,par,group,u,line=line)
        if name!='Remolino' and b.y<-20 and abs(b.x)<50:
            u=[[(338+q.x*.86,max(73+.59*abs(q.x),min(q.z,117+.25*abs(q.x)))) for q in [v[i] for i in face]] for face in faces]
            return geo(name,v,faces,paint,par,group,u,line=line)
    return geo(name,v,faces,pal,par,group,line=line)
rose=['8e475f','ab5872','72354b','71344f','e497a9','f6b3bd','b56379','ca768c']
def hair(a,b,c,w,pal=rose):
    # Eje en coordenadas de la lámina. La tercera coordenada crece hacia abajo.
    dx,dy,dz=Vector(c)-Vector(a)
    scale=w/math.hypot(dx,dz)
    return spike('Mechón',a,b,c,(dz*scale,0,-dx*scale),pal)
# Casquete con puntas en varias coronas.
def ell(name,o,size,color,par,group,n=16,h=8,line=1):
    v=[];f=[]
    for j in range(h+1):
        a=pi*(.001+.998*j/h)
        for i in range(n):
            t=2*pi*i/n
            v.append((o[0]+size[0]*sin(a)*sin(t),o[1]-size[1]*sin(a)*cos(t),o[2]-size[2]*cos(a)))
    for j in range(h):
        for i in range(n):
            a=j*n+i;b=j*n+(i+1)%n
            f.append((a,a+n,b+n,b))
    f.extend([list(range(n)),list(range(h*n,h*n+n))[::-1]])
    return geo(name,v,f,color,par,group,line=line)
ell('Cabello • base',(0,6,119),(62,61,37),'aa526a',neck,head,line=2)
ell('Nuca',(0,32,151),(55,34,44),'92425c',neck,head,line=2)
for j,(n,z,r,h,w) in enumerate([(10,95,50,-23,21),(13,115,74,-19,23),(14,136,77,3,19),(13,154,71,20,16)]):
    for i in range(n):
        t=2*pi*(i+j*.37)/n
        if cos(t)>(.38 if j<3 else .1):continue
        def polar(r,z,sk=0):return (r*sin(t+sk),4-r*cos(t+sk),z)
        a=polar(27,z+(-18 if j>1 else 21))
        b=polar(r*.81,z)
        c=polar(r+random.uniform(-4,5),z+h+random.uniform(-5,5),.08)
        spike('Corona • cabello',a,b,c,(w*cos(t),w*sin(t),0),rose)
for s in [-1,1]:
    for a,b,c,w in [((21,-16,129),(54,-25,139),(79,-10,146),15),((15,-19,123),(51,-32,121),(77,-18,111),16),((6,-31,123),(38,-39,110),(62,-26,89),17),((0,-28,121),(24,-44,103),(31,-38,71),18),((43,-28,119),(52,-37,139),(47,-31,161),9)]:
        mir=lambda p:(p[0]*s,*p[1:])
        hair(mir(a),mir(b),mir(c),w)
hair((0,-48,125),(0,-51,98),(0,-41,65),16)
for s in [-1,1]:
    hair((4*s,-49,125),(25*s,-51,116),(48*s,-42,103),11)
for i in range(11):
    t=i*2*pi/11
    a=(0,70,126)
    b=(sin(t)*38,70,130-cos(t)*34)
    c=(sin(t)*66,52,131-cos(t)*57)
    spike('Nuca • mechón',a,b,c,(18*cos(t),0,18*sin(t)),rose)
for s in [-1,1]:
    hair((s*20,-31,122),(s*44,-35,119),(s*74,-22,130),13)
    hair((s*42,-34,116),(s*56,-30,133),(s*52,-28,159),10)
    # Patillas por debajo de la sien.
    spike('Patilla',(s*41,-32,106),(s*55,-29,137),(s*54,-25,167),(0,14,2),rose)
# Remolino en la coronilla, visible desde la cámara del juego.
for i in range(10):
    t=2*pi*i/10+.25
    a=(0,1,91)
    b=(sin(t)*25,cos(t)*25+5,80)
    c=(sin(t+.12)*52,cos(t+.12)*51+6,91+6*cos(t))
    d=(15*cos(t),-15*sin(t),0)
    spike('Remolino',a,b,c,d,['a45165','c4788d','a2546b','ab5b70','f1abba','c26a80','da8996','a55468'],neck,head,1.5)
# Halo tallado con dos nervios y espinas angulares.
def ring(r,w,d,z,y,colors,line):
    v=[];f=[];m=[]
    for i in range(-20,21):
        t=2*pi*i/80
        for rad,dep in [(r+w,0),(r,-d),(r-w,0),(r,d)]:
            v.append((sin(t)*rad,y+dep+cos(t)*rad*.87,z-cos(t)*rad))
    for i in range(40):
        for j in range(4):
            a=i*4+j;b=i*4+(j+1)%4
            f.append([a,b,(b+4)%320,(a+4)%320])
            m.append(colors[j])
    f.extend([[3,2,1,0],[160,161,162,163]])
    m.extend(['180422']*2)
    geo('Rueda de espinas',v,f,m,torso,acc,line=line,edge=purple)
ring(127,9,8,165,10,['0b0413','311040','11041a','090310'],1.6)
ring(114,2,3,165,10,['1f0736','080111','250837','180323'],1)
for i in range(-3,3):
    t=(i+.5)*pi/5
    def radial(r,y):return (r*sin(t),10+y+r*cos(t)*.87,165-r*cos(t))
    spike('Espina',radial(92,-6),radial(129,-9),radial(166,0),(10*cos(t),-8.7*sin(t),10*sin(t)),['150420','471364','150820','090313','130422','9a3bbb','100220','060311'],torso,acc,1.9)


    spike('Espina • reverso',radial(92,6),radial(129,9),radial(166,0),(10*cos(t),-8.7*sin(t),10*sin(t)),['150420','471364','150820','090313','130422','9a3bbb','100220','060311'],torso,acc,1.6)
def camera(name,az,el=0,scale=7.29):
    data=bpy.data.cameras.new(name)
    data.type='ORTHO'
    data.ortho_scale=scale
    ob=bpy.data.objects.new(name,data)
    studio.objects.link(ob)
    a,t=radians(az),radians(el)
    u=Vector((sin(a)*cos(t),-cos(a)*cos(t),sin(t)))
    ob.location=Vector((0,0,3.15))+u*18
    ob.rotation_euler=(radians(90-el),0,a)
    return ob
cams=[camera(*p) for p in [('Frente',0),('Espalda',180),('Izquierda',90),('Derecha',-90),('Superior',0,90),('Inferior',0,-90),('Tres cuartos',32,10),('Isométrica',45,44)]]
sc.camera=cams[0]
def render(i,res):
    sc.camera=cams[i]
    sc.render.resolution_x=sc.render.resolution_y=res
    sc.render.filepath=str(out/(sc.camera.name+'.png'))
    bpy.ops.render.render(write_still=True)
if 'draft' in args:
    sc.cycles.samples=3
    for i in [0,6,1,3]:render(i,660)
    sys.exit(0)

# Texturas procedurales de energía. Se empacan en el archivo de Blender.
def plasma(seed):
    rng=np.random.default_rng(seed)
    h,w=768,384
    y,x=np.mgrid[0:h,0:w].astype('f')
    x/=w;y/=h
    def noise(x,y,s,t):
        g=rng.uniform(-1,1,(128,128)).astype('f')
        u=x*s;v=y*t
        i=np.floor(u).astype(int)%127;j=np.floor(v).astype(int)%127
        a=u%1;b=v%1
        a=a*a*(3-2*a);b=b*b*(3-2*b)
        return ((1-a)*g[j,i]+a*g[j,i+1])*(1-b)+((1-a)*g[j+1,i]+a*g[j+1,i+1])*b
    def sat(x):return np.clip(x,0,1)
    u=x+.16*noise(x,y,3,4)+.043*noise(x,y,9,13)+.008*noise(x,y,27,27)
    v=y+.07*noise(x,y,4,7)+.017*noise(x,y,15,18)
    n=noise(u,v,7,4)*.55+noise(u,v,12,6)*.26+noise(u,v,25,13)*.22+noise(u,v,53,30)*.13+noise(u,v,108,62)*.035
    a=.94-abs(2*u-1)*1.42-y**1.55*1.13+n*.88
    mask=sat(9*x)*sat(9*(1-x))*sat(9*(1-y))*sat(y*(30 if seed==0 else 8))
    val=sat(a*.95+.1)
    dark=sat((noise(u+.15,v,7,4)+.23*n-.21)*14)
    k=sat((.62-abs(a-.57))*1.72)
    hot=sat((a-.47)*2.4)
    rgba=np.empty((h,w,4),'f')
    rgba[:,:,0]=.025+k**3*.29+hot**2*.77
    rgba[:,:,1]=.003+k**4*.039+hot**3*.61
    rgba[:,:,2]=.14+k**2*.86
    rgba[:,:,:3]*=(1-dark[:,:,None]*.996)
    rgba[:,:,3]=mask*sat((a+.14)*3.8)*sat(.35+val*1.7)
    im=bpy.data.images.new('Fuego violeta %02d'%seed,width=w,height=h,alpha=True)
    im.colorspace_settings.name='Non-Color'
    im.pixels.foreach_set(rgba.ravel())
    im.pack()
    return mat('Energía %02d'%seed,im,1.39)
flames=[plasma(i) for i in range(4)]
def float_loop(ob,amount,phase,turn=0,axis=2):
    p=ob.location.copy()
    a=ob.rotation_euler.copy()
    for j in range(9):
        t=pi*j/4+phase
        ob.location.z=p.z+amount*(sin(t)-sin(phase))
        ob.rotation_euler[axis]=a[axis]+turn*(cos(t)-cos(phase))
        ob.keyframe_insert('location',index=2,frame=1+15*j)
        ob.keyframe_insert('rotation_euler',index=axis,frame=1+15*j)
def flame(x,y,z,w,h,ang,lean,seed):
    v=[];f=[];uv=[]
    z=min(z,645)
    for j in range(9):
        t=j/8
        for i in range(5):
            u=i/4-.5
            du=w*u*(1-.18*t)+lean*t+14*sin(6*t+seed)
            dv=28*u*u+12*sin(t*5+seed)
            v.append((x+du*cos(ang)-dv*sin(ang),y+du*sin(ang)+dv*cos(ang),z-h*t-abs(u)*34*(1-t)))
    for j in range(8):
        for i in range(4):
            k=j*5+i
            face=(k,k+1,k+6,k+5)
            f.append(face)
            uv.append([(1254*(l%5)/4,1254*(1-(l//5)/8)) for l in face])
    ob=geo('Llama • velo',v,f,flames[seed%4],fxroot,vfx,uv)
    float_loop(ob,.10,seed,.095,1)
for s in [-1,1]:
    for i,(x,y,z,w,h,t,lean) in enumerate([(127,112,640,260,377,0,136),(214,78,656,209,321,.68,80),(112,86,362,218,389,-.15,86),(190,109,332,248,317,.4,62),(82,122,230,230,267,0,-30),(243,30,355,183,234,.26,75),(186,22,675,237,218,.29,77),(226,-28,674,139,256,1.18,-10),(135,105,554,237,330,.72,-6),(155,20,248,155,208,1.03,-24),(175,5,637,244,264,1.20,-75)]):
        flame(s*x,y,z,w,h,t*s,lean*s,i+(s+1)//2)
    flame(66*s,116,658,218,314,.1,36*s,3)
    flame(143*s,132,490,194,336,.23,28*s,1)
    flame(116*s,93,293,277,246,.13,43*s,2)
    flame(100*s,101,627,210,236,1.28*s,44*s,2)
    flame(172*s,88,653,216,351,.15*s,31*s,3)
    flame(84*s,75,219,202,265,.3*s,4*s,1)
    flame(101*s,110,333,204,201,.17*s,141*s,0)
    flame(202*s,-81,650,240,335,1.05*s,27*s,2)
    flame(157*s,-103,509,210,381,1.25*s,19*s,1)
    flame(154*s,-91,314,246,300,1.14*s,21*s,3)
    flame(65*s,-114,360,224,298,.6*s,34*s,0)
    flame(209*s,-81,618,239,284,.69*s,-34*s,0)
    flame(153*s,133,608,264,317,.14*s,19*s,0)
    flame(206*s,51,303,254,253,.19*s,31*s,2)
    flame(96*s,-61,654,290,278,1.74*s,38*s,1)
    flame(86*s,12,289,309,302,1.53*s,16*s,0)
# Fragmentos de obsidiana con vetas iluminadas.
import bmesh
def rock(x,y,z,r,idx):
    bm=bmesh.new()
    for i in range(18):
        u=Vector([random.gauss(0,1) for _ in range(3)]).normalized()
        bm.verts.new((u.x*.8,u.y*.74,u.z*1.18))
    bmesh.ops.convex_hull(bm,input=list(bm.verts))
    bm.verts.index_update()
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    vs=[(x+r*(p.co.x+p.co.z*.27),y+r*p.co.y,z-r*p.co.z) for p in bm.verts]
    fs=[];ms=[]
    for f in bm.faces:
        fs.append([q.index for q in f.verts])
        k=f.normal.dot(Vector((-.57,-.12,.77)))+random.uniform(-.22,.18)
        ms.append('7a329b' if k>.96 else '421451' if k>.69 else '260835' if k>.23 else '10051b' if k>-.30 else '07020d')
    bm.free()
    ob=geo('Obsidiana %02d'%idx,vs,fs,ms,fxroot,vfx,line=2.8 if r>15 else 1.4)
    float_loop(ob,.07+.003*r,idx,.37)
for i,p in enumerate([(-242,22,65,30),(-172,68,119,32),(-111,32,178,29),(-264,24,381,24),(-240,-58,531,39),(-235,-3,614,25),(193,17,154,40),(233,48,65,21),(118,27,176,26),(265,-28,384,25),(215,-38,545,39),(175,98,607,21),(-162,98,430,21),(166,76,421,21),(-60,126,564,23),(44,137,134,16)]):rock(*p,i)
for s in [-1,1]:
    for i,(x,y,z,r) in enumerate([(185,-137,416,17),(120,-132,114,16),(243,-86,224,15),(204,-119,526,13),(119,162,316,23),(165,133,584,19)]):
        rock(s*x,y,z,r,67+i+(s+1)*3)
for i in range(38):
    rock(random.choice([-1,1])*random.randint(142,299),random.randint(-60,116),random.choice([random.randint(63,205),random.randint(347,621)]),random.uniform(2,9),i)
def compositor():
    sc.render.film_transparent=True
    sc.view_layers[0].name='Edición'
    sc.view_layers[0].use=False
    hero=sc.view_layers.new('Personaje')
    effect=sc.view_layers.new('Llamas')
    hero.layer_collection.children[vfx.name].exclude=True
    for c in (head,body,ink,acc):
        effect.layer_collection.children[c.name].exclude=True
    nt=bpy.data.node_groups.new('Resplandor violeta','CompositorNodeTree')
    sc.compositing_node_group=nt
    nt.interface.new_socket(name='Image',in_out='OUTPUT',socket_type='NodeSocketColor')
    rl=nt.nodes.new('CompositorNodeRLayers')
    rl.layer=hero.name
    flames=nt.nodes.new('CompositorNodeRLayers')
    flames.location=(-600,310)
    flames.layer=effect.name
    bg=nt.nodes.new('CompositorNodeAlphaOver')
    bg.location=(-260,350)
    bg.inputs['Background'].default_value=(.0012,.00045,.0022,1)
    nt.links.new(flames.outputs['Image'],bg.inputs['Foreground'])
    mix=nt.nodes.new('CompositorNodeAlphaOver')
    mix.location=(270,220)
    nt.links.new(bg.outputs[0],mix.inputs['Background'])
    nt.links.new(rl.outputs['Image'],mix.inputs['Foreground'])
    g=nt.nodes.new('CompositorNodeGlare')
    g.location=(540,220)
    for k,val in [('Type','Fog Glow'),('Quality','High'),('Size',.29),('Threshold',.67),('Strength',.56)]:
        g.inputs[k].default_value=val
    out_node=nt.nodes.new('NodeGroupOutput')
    out_node.location=(850,220)
    nt.links.new(mix.outputs[0],g.inputs['Image'])
    nt.links.new(g.outputs['Image'],out_node.inputs[0])
compositor()
sc.frame_set(1)
if 'fx' in args:
    sc.cycles.samples=6
    for i in [0,3,4,6]:render(i,656)
    sys.exit(0)

sc.camera=cams[0]
sc.render.resolution_x=sc.render.resolution_y=1254
sc.render.filepath='//Renders/Sukuna_'
sc.cycles.preview_samples=8
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        sp=area.spaces.active
        sp.overlay.show_overlays=False
        sp.region_3d.view_perspective='CAMERA'
        sp.region_3d.view_camera_zoom=8
        sp.shading.type='SOLID'
        sp.shading.color_type='TEXTURE'
        sp.shading.light='FLAT'
        sp.shading.show_backface_culling=True
        sp.shading.background_type='VIEWPORT'
        sp.shading.background_color=(.012,.006,.02)
for ob in vfx.objects:
    if ob.name.startswith('Llama'):ob.hide_set(True,view_layer=sc.view_layers[0])
sc['Notas']='F12 para ver la ilustración con el aura. La capa Edición oculta los velos de fuego para facilitar el modelado. Ciclo de 120 fotogramas.'
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(out/'Sukuna.blend'),compress=True)
if 'export' not in args:
    for i in (0,6,1,2,3,4,5,7):
        render(i,1254 if i in [0,6] else 960)
# Copia de intercambio con las piezas agrupadas y la textura integrada.
sc.frame_set(1)
bpy.context.view_layer.update()
for m in list(cache.values()):
    if m.name.startswith('Energía'):continue
    nt=m.node_tree
    nt.nodes.clear()
    output=node(nt,'OutputMaterial',420,0)
    bs=node(nt,'BsdfPrincipled',60,0)
    bs.inputs['Base Color'].default_value=m.diffuse_color
    bs.inputs['Roughness'].default_value=.9
    if m==paint:
        tex=node(nt,'TexImage',-280,0)
        tex.image=ref
        nt.links.new(tex.outputs[0],bs.inputs['Base Color'])
    nt.links.new(bs.outputs[0],output.inputs[0])
bpy.ops.object.select_all(action='DESELECT')
pieces=[]
for part in [torso,neck,*arms.values(),*legs.values(),acc]:
    meshes=[ob for ob in part.objects if ob.type=='MESH'] if part==acc else [ob for ob in part.children if ob.type=='MESH' and ob not in list(acc.objects)]
    meshes.extend([ob for ob in list(ink.objects) if ob.parent in meshes])
    for ob in meshes:ob.select_set(True)
    bpy.context.view_layer.objects.active=meshes[0]
    bpy.ops.object.join()
    merged=bpy.context.view_layer.objects.active
    merged.name='Halo' if part==acc else 'Malla '+part.name
    pieces.append(merged)
    bpy.ops.object.select_all(action='DESELECT')
for ob in pieces+[root,neck,torso,*arms.values(),*legs.values()]:ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(out/'Sukuna.glb'),use_selection=True,export_format='GLB',export_animations=False)
print('GLB finalizado',len(pieces))

