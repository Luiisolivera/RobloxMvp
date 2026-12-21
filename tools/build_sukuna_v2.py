"""Blender 5.3 en segundo plano. Coordenadas de patronaje en píxeles de la guía."""
import bpy, bmesh, math, sys
import numpy as np
from math import sin, cos, pi
from mathutils import Vector
from pathlib import Path

assert bpy.app.background
out = Path(__file__).resolve().parents[1] / "art/Bosses/Sukuna/V2"
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.samples = 5
scene.cycles.max_bounces = 1
scene.cycles.use_denoising = False
scene.view_settings.view_transform = 'Standard'
scene.world = bpy.data.worlds.new('Grafito')
scene.world.color = (.022, .021, .034)
scene.render.image_settings.color_mode = 'RGB'
scene.render.resolution_percentage = 100
unit = 1/64
def world(p):
    return Vector((p[0], p[1], 416-p[2])) * unit

# Empaquetar las zonas pintadas sin reducirlas al tamaño de una tesela.
guide = bpy.data.images.load(str(out/'Guia.png'))
assert tuple(guide.size) == (1254, 1254)
pixels = np.empty(1254*1254*4,'f')
guide.pixels.foreach_get(pixels)
pixels = pixels.reshape(1254,1254,4)[::-1]
atlas = np.zeros((1024,1024,4),'f')
atlas[:,:,3] = 1
regions = [(73,97,376,419,0,0), (484,97,795,419,324,0),
           (872,240,985,370,320,380), (1098,760,1244,933,445,380),
           (63,764,205,865,655,0)]
for x,y,r,b,u,v in regions:
    atlas[v:v+b-y,u:u+r-x] = pixels[y:b,x:r]
palette = {}
def uv(color, p):
    if callable(color):
        x,y = color(*p)
        for a,b,r,d,u,v in regions:
            if a<=x<r and b<=y<d:
                return ((x-a+u)/1024, 1-(y-b+v)/1024)
        raise ValueError((x,y))
    if color not in palette:
        idx = len(palette)
        x,y = 20+32*(idx%31), 876+32*(idx//31)
        assert y<1009
        rgb = np.array(list(bytes.fromhex(color)))/255
        atlas[y-15:y+15,x-15:x+15,:3] = rgb
        palette[color] = (x/1024,1-y/1024)
    return palette[color]

ink = '100c1b'
navy = ['242743','11122a','191b36','282c51','12132c','20203e','2c3158']
silk = ['eee8f6','b2a8c7','c8bfd9','b4a7c1','aaa1bf','beb4d0','e2daec']
skin = ['efc7ae','c09484','b68476','bc8e7b','bc897b','c89785','edc6ac']
parts = {'Torso':(0,0,228), 'Head':(0,0,113)}
for s in [-1,1]:
    side = 'Left' if s>0 else 'Right'
    parts[side+'Arm'] = (s*62,0,158)
    parts[side+'Leg'] = (s*32,0,245)
batches = {k:[] for k in parts}

def solid(part, name, points, faces, shades, line=1.2):
    # Sólidos cerrados, con casco de tinta invertido para el contorno exterior.
    me = bpy.data.meshes.new(name)
    me.from_pydata([world(p)-world(parts[part]) for p in points],[],faces)
    layer = me.uv_layers.new()
    for poly,c in zip(me.polygons,shades,strict=True):
        for li in poly.loop_indices:
            layer.data[li].uv = uv(c,points[me.loops[li].vertex_index])
    bm = bmesh.new()
    bm.from_mesh(me)
    assert all(e.is_manifold for e in bm.edges), name
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.normal_update()
    if line:
        shell = bmesh.ops.duplicate(bm,geom=list(bm.verts)+list(bm.edges)+list(bm.faces))['geom']
        outer = [f for f in shell if isinstance(f,bmesh.types.BMFace)]
        bm.normal_update()
        for v in shell:
            if isinstance(v,bmesh.types.BMVert):
                v.co += v.normal * (line*unit)
        bmesh.ops.reverse_faces(bm,faces=outer)
        layer = bm.loops.layers.uv.active
        for f in outer:
            for loop in f.loops:
                loop[layer].uv = uv(ink,None)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name,me)
    scene.collection.objects.link(ob)
    ob.location = world(parts[part])
    batches[part].append(ob)

def loft(part,name,rows,shade,top,bottom,line=1.2):
    n = len(rows[0])
    f,colors = [],[]
    for j in range(len(rows)-1):
        for i in range(n):
            a,b = j*n+i,j*n+(i+1)%n
            f.append([a,a+n,b+n,b])
            colors.append(shade(i,j))
    f.extend([list(range(n)),list(range(len(rows)*n-1,(len(rows)-1)*n-1,-1))])
    solid(part,name,sum(rows,[]),f,colors+[top,bottom],line)

def box(part,name,rows,face,back,sides,cap,line=1.2):
    rings = []
    for z,x,y,w,d,r in rows:
        rings.append([(x+a,y+b,z) for a,b in [(-w+r,-d),(w-r,-d),(w,-d+r),(w,d-r),
                        (w-r,d),(-w+r,d),(-w,d-r),(-w,-d+r)]])
    colors = [face,*sides[:3],back,*sides[4:]]
    loft(part,name,rings,lambda i,j:colors[i],cap,sides[2],line)

def clamp(x,a,b): return max(a,min(b,x))
box('Torso','Kimono cruzado',[(124,0,0,52,27,4),(131,0,0,62,34,4),
    (192,0,0,61,34,4),(207,0,0,64,36,5),(221,0,0,58,32,4)],
    lambda x,y,z:(134+x*.98,clamp(768+(z-128)*1.08,770,860)),
    lambda x,y,z:(638-x*.89,clamp(z,133,210)),['9387a9',*silk[1:6],'988eac'],'e7e3ef')
box('Torso','Obi de rombos',[(214,0,0,63,36,4),(217,0,0,65,38,4),
    (244,0,0,65,38,4),(247,0,0,63,36,4)],lambda x,y,z:(225+x*.99,clamp(z,217,243)),
    lambda x,y,z:(638-x*.90,clamp(z,218,243)),navy,'292845',1.65)
for z in (216,230,245):
    box('Torso','Cordón',[(z-1,0,0,65.4,38.5,4),(z+1,0,0,65.4,38.5,4)],
        '0d0e21','0d0e21',navy,'343656',0)
# Vueltas independientes con costado alto y caída en V.
for n,profile in enumerate([[(103,51,41,11),(107,53,43,11),(121,50,42,12),(128,48,40,11)],
                           [(117,51,41,13),(123,56,45,16),(130,52,44,21),(134,45,40,20)]]):
    rows = []
    for z,w,d,dip in profile:
        rows.append([(w*sin(t),-d*cos(t),z+dip*(1-abs(sin(t)))**1.6) for t in np.arange(32)*pi/16])
    def scarf(i,j):
        t = (i+.5)*pi/16
        if abs(cos(t))<.48:
            return ['303457','181c39','10122a'][j]
        if cos(t)>0:
            return lambda x,y,z:(225+.9*x,clamp(z,112,149-.40*abs(x)))
        return lambda x,y,z:(638-.91*x,clamp(z,110,148-.43*abs(x)))
    loft('Torso','Bufanda',rows,scarf,'242849','0b0c1a',1.5)

for s in (-1,1):
    side = 'Left' if s>0 else 'Right'
    arm,leg = side+'Arm',side+'Leg'
    rows = []
    for x,t,b,d in [(58,135,189,29),(67,129,193,32),(110,127,216,34),(139,126,234,36),(144,127,232,35)]:
        rows.append([(s*(x-max(0,z-192)*.1),y,z) for y,z in
            [(-d+4,t),(d-4,t),(d,t+5),(d,190),(d-5,b),(0,b+1),(-d+5,b),(-d,190),(-d,t+5)]])
    def sleeve(i,j):
        if i in (2,3):
            return lambda x,y,z:(638-s*clamp(abs(x)*.93,63,129),clamp(z,132,186+.56*(abs(x)-60)))
        if i in (6,7):
            return lambda x,y,z:(225+s*clamp(abs(x)-1,66,138),clamp(z,132,186+.55*(abs(x)-60)))
        return ['dfdaeb','d5cde2','','','786e90','5e536e','','','e9e4f0'][i]
    loft(arm,'Manga de campana',rows,sleeve,'aea6c4','b9aec9',1.6)
    def cuff(name,a,b,w,face,sides,cap,line):
        rows = []
        for x,r in [(a,w-2),(a+2,w),(b-2,w),(b,w-2)]:
            rows.append([(s*x,y,160+z) for y,z in [(-r+4,-r),(r-4,-r),(r,-r+4),(r,r-4),
                (r-4,r),(-r+4,r),(-r,r-4),(-r,-r+4)]])
        colors = [cap,sides[0],sides[1],sides[2],sides[3],sides[4],face,sides[6]]
        loft(arm,name,rows,lambda i,j:colors[i],face,face,line)
    cuff('Puño',132,197,33,'d3aa94',skin,'efc8b4',1.7)
    for a in (143,158):
        cuff('Banda de muñeca',a,a+10,34,'11111f',navy,'252640',.8)
    box(leg,'Pantalón',[(248,32*s,0,26,25,5),(350,46*s,0,31,29,5),
        (381,49*s,0,34,30,6),(390,50*s,0,33,30,4)],'141529','171932',navy,'262742')
    for z,h,w,d,c in [(385,7,35,32,'111326'),(392,15,37,40,'bc897e'),(406,9,40,43,'19172a')]:
        box(leg,'Sandalia',[(z,53*s,-6,w-3,d-3,5),(z+3,53*s,-6,w,d,6),(z+h,53*s,-6,w,d,6)],
            lambda x,y,z:(225+s*clamp(abs(x)*.98,20,89),clamp(z,386,413)),
            lambda x,y,z:(638-s*clamp(abs(x)*.94,20,80),clamp(z,387,413)),
            navy if z!=392 else skin,c,1.3)
    box(leg,'Correa lateral',[(389,53*s,-14,37,9,3),(398,53*s,-10,39,10,3),
        (407,53*s,-6,39,11,3)],'221e2c','191825',navy,'31324c',.95)
    # Tiras cruzadas sobre la sandalia.
    for sign in (-1,1):
        box(leg,'Tira',[(389,53*s+sign*20,-29,7,12,3),(395,53*s+sign*12,-40,7,7,3),
            (406,53*s+sign*5,-46,5,3,2)],'1e1c2b','1e1c2b',navy,'36364d',.75)
    rows = []
    for j,(z,w,d,gap) in enumerate([(245,62,35,1),(305,78,42,7),(367,92,49,13)]):
        row = []
        for k,(t,h) in enumerate([(0,1),(.23,1.01),(.47,.92),(.74,.89),(.94,.83),(1,.57),
                (1.02,.12),(.98,-.6),(.88,-.85),(.65,-.94),(.48,-.89),(.25,-1.02),(0,-1)]):
            x = s*(gap*(1-t)*(k<5)+t*w)-j*7*(1-min(1,t*4))*(k<5)
            if k==12: x -= s*.35
            row.append((x,-h*d,z+([2,1,0,-1,-3,-4,-5,-4,-3,0,1,0,0][k] if j==2 else 0)))
        rows.append(row)
    def fold(i,j):
        if i<5:
            return lambda x,y,z:(225+x*.94,clamp(z,249,363-.06*abs(x)))
        if i<8:
            return lambda x,y,z:(929+y*.8,clamp(z,250,359))
        if i<12:
            return lambda x,y,z:(639-.9*x,clamp(z,249,361))
        return '322b45'
    loft('Torso','Faldón plisado',rows,fold,'a598b4','625771',1.45)
box('Torso','Pliegue interior',[(247,0,-17,16,14,2),(359,-14,-21,27,17,3)],
    'c9bfd6','b5aaca',silk,'c0b2c2',1)
# Cara curvada con el dibujo ampliado de los cuatro sellos.
rows = []
for z,w,d in [(47,25,24),(56,31,30),(68,34,33),(83,34,34),(99,32,32),(110,29,29),(117,22,25)]:
    row = [(w*t,-d+3.5*abs(t)**3,z) for t in [-.94,-.76,-.45,0,.45,.76,.94]]
    row += [(w,-d+10,z),(w,d-8,z),(.74*w,d,z),(-.74*w,d,z),(-w,d-8,z),(-w,-d+10,z)]
    rows.append(row)
def face(i,j):
    if i<6:
        return lambda x,y,z:(clamp(1171+x*2.23,1105,1237),clamp(767+(z-54)*2.49,768,921))
    if i in (6,12): return 'bd907f'
    return 'c29885' if j>=3 else 'a55a64'
loft('Head','Rostro y sellos',rows,face,'9c5264','9f7369',1.25)
for s in (-1,1):
    # El tatuaje envuelve la arista de la mejilla.
    box('Head','Sello mandibular',[(89,31*s,-30.5,.45,1.3,.3),(96,29*s,-30,1.1,2,.45),
        (98,26*s,-30.7,1.2,1.5,.5),(107,24*s,-29,1,1.6,.5),(113,17*s,-26,1,1.6,.5)],
        ink,ink,[ink]*7,ink,0)
    box('Head','Oreja',[(80,34*s,-1,3,5,2),(84,35*s,-1,6,8,3),
        (95,35*s,-1,5,7,3),(101,34*s,-1,3,4,2)],'c99484','be8b80',skin,'e7c0ab',1.2)
    box('Head','Hélix',[(84,s*37,-3,2,3,1),(88,s*39,-3,2,4,1),(95,s*37,-2,2,3,1)],
        '925d5d','995f5e',skin,'b28372',.55)
# Capas de pelo, los planos claros se orientan hacia la coronilla.
for z,w,h,y,color in [(56,37,23,3,'a84f66'),(74,32,28,19,'73334b')]:
    rings=[]
    for a in [.15,.65,1.1,1.65,2.2,2.65,3.0]:
        rings.append([(w*sin(a)*sin(t),y-w*.91*sin(a)*cos(t),z-h*cos(a)) for t in np.arange(16)*pi/8])
    loft('Head','Base del pelo',rings,lambda i,j:color,color,color,1)
def lock(a,b,c,across,width):
    a,b,c = map(Vector,(a,b,c))
    axis = (c-a).normalized()
    u = Vector(across)
    u = (u-axis*u.dot(axis)).normalized()
    v = axis.cross(u).normalized()
    rings=[]
    for center,w in [(a,.28),(b,1), (b.lerp(c,.6)-v*width*.09,.52),(c,.05)]:
        rings.append([center+width*w*(u*x+v*y) for x,y in
                      [(-1,0),(-.33,-.55),(.55,-.39),(1,0),(.25,.62),(-.6,.42)]])
    shades = []
    for j in range(3):
        for i in range(6):
            p,q = rings[j][i],rings[j][(i+1)%6]
            normal = (q-p).cross(rings[j+1][i]-p).normalized()
            k = normal.dot(Vector((-.34,-.32,-.87)))+.15*j
            shades.append('ffbfcb' if k>1.03 else 'ef9bad' if k>.68 else 'da8296' if k>.34
                          else 'c66a83' if k>0 else 'a44f67' if k>-.4 else '78364e')
    loft('Head','Mechón',rings,lambda i,j:shades[j*6+i],'803d59','f3a3b2',.72)
for j,(n,z,r,dz,w) in enumerate([(10,30,42,-15,13),(13,44,57,-14,14),
        (15,56,64,-5,13),(15,68,59,5,12),(13,77,49,14,10)]):
    for i in range(n):
        t = 2*pi*(i+.43*(j%2))/n
        if cos(t)>(.52 if j<3 else .09): continue
        def radial(r,z,offset=0): return (r*sin(t+offset),4-r*cos(t+offset),z)
        lock(radial(19,52+j*2),radial(r*.69,z),radial(r+2*sin(i*14),z+dz+3*sin(i*4),.13),
             (cos(t),sin(t),0),w)
for s in (-1,1):
    for a,b,c,w in [((20,-15,55),(36,-23,68),(58,-12,80),11),
                     ((20,-17,57),(42,-19,57),(63,-9,49),12),
                     ((14,-19,57),(36,-24,44),(49,-16,25),13),
                     ((4,-20,55),(19,-26,34),(26,-18,12),13),
                     ((20,-22,54),(38,-30,50),(53,-24,40),9),
                     ((9,-29,55),(25,-34,42),(36,-28,29),10),
                     ((3,-30,58),(14,-36,47),(23,-33,34),8),
                     ((27,-17,55),(35,-22,65),(33,-20,84),7)]:
        lock(*[(x*s,y,z) for x,y,z in (a,b,c)],(s*(a[2]-c[2]),0,c[0]-a[0]),w)
lock((-1,-24,58),(-2,-32,33),(0,-21,8),(1,0,0),14)
lock((0,-29,59),(3,-36,46),(12,-31,26),(1,0,0),9)
for i in range(9):
    t = 2*pi*i/9
    lock((0,3,37),(17*sin(t),4+17*cos(t),26),(34*sin(t+.16),5+34*cos(t+.16),20+5*sin(t)),
         (cos(t),-sin(t),0),10)
for i in range(10):
    t = 2*pi*i/10
    lock((0,30,54),(23*sin(t),45,56-22*cos(t)),(42*sin(t+.14),36,56-38*cos(t+.14)),
         (cos(t),0,sin(t)),11)

im = bpy.data.images.new('Sukuna',width=1024,height=1024,alpha=False)
im.pixels.foreach_set(atlas[::-1].copy().ravel())
im.filepath_raw = str(out/'Atlas.png')
im.file_format = 'PNG'
im.save()
im.pack()
material = bpy.data.materials.new('Sukuna • seda y tinta')
material.use_nodes = True
material.use_backface_culling = True
nt = material.node_tree
tex = nt.nodes.new('ShaderNodeTexImage')
tex.image = im
tex.location = (-600,350)
shader = nt.nodes.get('Principled BSDF')
nt.links.new(tex.outputs[0],shader.inputs['Base Color'])
shader.inputs['Roughness'].default_value = .95
objects = {}
for part,group in batches.items():
    bpy.ops.object.select_all(action='DESELECT')
    for ob in group: ob.select_set(True)
    bpy.context.view_layer.objects.active = group[0]
    bpy.ops.object.join()
    obj = group[0]
    obj.name = obj.data.name = part
    obj.data.materials.append(material)
    objects[part] = obj
    print(part, len(obj.data.vertices),sum(len(p.vertices)-2 for p in obj.data.polygons))
bpy.ops.export_scene.gltf(filepath=str(out/'Sukuna.glb'),export_format='GLB',export_animations=False,
                          export_image_format='AUTO')
# El sombreado de ilustración en Blender respeta los contornos de una cara de Roblox.
emit = nt.nodes.new('ShaderNodeEmission')
geo = nt.nodes.new('ShaderNodeNewGeometry')
mix = nt.nodes.new('ShaderNodeMixShader')
tr = nt.nodes.new('ShaderNodeBsdfTransparent')
nt.links.new(tex.outputs[0],emit.inputs[0])
nt.links.new(geo.outputs['Backfacing'],mix.inputs[0])
nt.links.new(emit.outputs[0],mix.inputs[1])
nt.links.new(tr.outputs[0],mix.inputs[2])
nt.links.new(mix.outputs[0],nt.nodes.get('Material Output').inputs[0])
scene.cycles.transparent_max_bounces = 64
cam = bpy.data.cameras.new('Inspección')
camera = bpy.data.objects.new(cam.name,cam)
scene.collection.objects.link(camera)
scene.camera = camera
def aim(az,el,width,focus=3.2):
    a,t = map(math.radians,(az,el))
    cam.type = 'ORTHO'
    cam.ortho_scale = width
    camera.location = Vector((0,0,focus))+18*Vector((sin(a)*cos(t),-cos(a)*cos(t),sin(t)))
    camera.rotation_euler = (pi/2-t,0,a)
def render(name,az,el,width,focus=3.2):
    aim(az,el,width,focus)
    scene.render.filepath = str(out/(name+'.png'))
    bpy.ops.render.render(write_still=True)
draft = 'draft' in sys.argv
scene.render.resolution_x = scene.render.resolution_y = 680 if draft else 1254
aim(0,0,7.2)
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        sp = area.spaces.active
        sp.overlay.show_overlays = False
        sp.region_3d.view_perspective = 'CAMERA'
        sp.shading.type = 'SOLID'
        sp.shading.light = 'FLAT'
        sp.shading.color_type = 'TEXTURE'
        sp.shading.show_backface_culling = True
bpy.context.preferences.filepaths.save_version = 0
if not draft: bpy.ops.wm.save_as_mainfile(filepath=str(out/'Sukuna.blend'),compress=True)
render('Frente',0,0,7.2)
render('Espalda',180,0,7.2)
render('Perfil',90,0,7.2)
# Misma perspectiva vertical y distancia de GalleryInspection, normalizadas a 12 studs.
height = max((o.matrix_world @ v.co).z for o in objects.values() for v in o.data.vertices)
aim(0,math.degrees(.12),7.2,height/2)
cam.type = 'PERSP'
cam.angle = math.radians(40)
camera.location = Vector((0,0,height/2))+Vector((0,-cos(.12),sin(.12)))*(23*height/12)
scene.render.filepath = str(out/'Inspeccion.png')
bpy.ops.render.render(write_still=True)
for s,side in [(-1,'Right'),(1,'Left')]:
    objects[side+'Arm'].rotation_euler.y = s*.91
render('Combate',28,9,7.2)
render('Rostro',-12,3,2.85,5.13)
render('Isometrica',40,42,7.2)
