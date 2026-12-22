"""Hidan R6 con guadaña dorsal. Ejecutar en Blender en segundo plano."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from r6_body import *

out=ROOT/"art/Bosses/Hidan"
palette=dict(skin="FFC396",cloth="2C292F",pants="191821",ink="120F16",red="902933",
    cloud="A4323B",white="FFF4E0",silver="CBC8CE",shade="928D99",iris="725461",
    steel="C0BCC5",dark="554E59",shoe="2A2932",sole="161521",bone="E2DFE4",
    blade="BD3240",edge="EBE8EB",rope="453D39")

def dot(x,y,z,r,c):
    b.tube((x,y+.012,z),(x,y-.012,z),r,c,16)

def stroke(points,r,c):
    for a,d in zip(points,points[1:]):
        b.tube(a,d,r,c,7)

def head():
    b.group("Expression")
    b.part("Face","Head")
    for s in [-1,1]:
        def patch(points,y,c):
            b.plate([(x*s,z) for x,z in points],y,.014,c)
        patch([(.14,7.98),(.76,8.11),(.57,7.82),(.26,7.82)],-.95,"ink")
        patch([(.19,7.95),(.665,8.05),(.55,7.85),(.26,7.85)],-.966,"white")
        for i,(r,c) in enumerate([(.11,"ink"),(.084,"iris"),(.064,"ink")]):
            dot(.39*s,-.99-.024*i,7.937,r,c)
        dot(.35*s,-1.062,7.96,.023,"white")
        patch([(.105,8.1),(.18,8.045),(.78,8.19),(.69,8.22),(.16,8.135)],-1.06,"ink")
        b.block(s*.997,-.59,7.79,.24,.32,.44,"skin",.11)
    stroke([(-.21,-.95,7.37),(-.11,-.95,7.395),(.105,-.95,7.395),(.21,-.95,7.37)],.019,"ink")
    b.part("Hair","Head")
    def line(t):
        x,y=[v/(abs(v)**.45) if v else 0 for v in (sin(t),-cos(t))]
        z=8.43-.105*abs(y)**8-.9*(1-max(0,-y)**.4)-.4*max(y,0)
        return [(1.05*x,1.01*y,z),(1.1*x,1.06*y,z+.09),
                (1.12*x,1.08*y,8.57+.17*abs(x)),(.96*x,.98*y,8.94),
                (.62*x,.16+.7*y,9.16),(.22*x,.34+.28*y,9.21)]
    b.loft([list(row) for row in zip(*(line(i*tau/48) for i in range(48)))],
           ["shade","silver","silver","silver","silver"])
    for i in range(16):
        stroke(line(i*tau/16)[1:],.014,"dark")
    for s in [-1,1]:
        b.block(1.001*s,0,8.13,.156,1.39,.76,"silver",.07,slope=-.32)
    b.block(0,.8,7.93,1.85,.44,1.56,"silver",.18)
    for i in range(-3,4):
        stroke([(i*.225,1.026,7.32),(i*.24,1.026,8.44)],.013,"shade")

def weapon():
    b.group("Weapon")
    b.part("Scythe","Spine")
    def pole(t):
        return (1.66-.59*t,1.55,1.29+t)
    b.tube(pole(0),pole(8.24),.129,"ink")
    b.tube(pole(.04),pole(8.2),.132,"red")
    b.tube(pole(.29),pole(2.01),.153,"white")
    for i in range(9):
        t=.3+i*.21
        b.tube(pole(t),pole(t+.026),.159,"rope")
    for t in [0,8.08]:
        b.tube(pole(t),pole(t+.2),.19,"ink")
        b.tube(pole(t+.04),pole(t+.16),.196,"blade")
    for j in range(3):
        t=7.78-j*.78
        b.tube(pole(t-.34),pole(t+.34),.194,"dark")
        b.tube(pole(t-.3),pole(t+.3),.201,"steel")
        x,y,z=pole(t)
        def point(u,k):
            w=(1-.17*j)
            return x-w*(3.92*u-2.22*u*u)+k*.26*(1-u*u),z-w*(2.1*u+1.38*u*u)-k*.285*(1-u*u)
        for a,d,c in [(-1,-.68,"edge"),(-.68,.88,"blade"),(.88,1,"red")]:
            b.plate([point(i/16,k) for k,steps in [(a,range(17)),(d,range(15,-1,-1))] for i in steps],y,.129 if c=="blade" else .115,c)
    b.part("Cord","Spine")
    path=[pole(0),(1.93,1.55,1.16),(2.15,1.51,1.43),(2.11,1.5,2.12),
          (1.62,1.49,2.81),(.07,1.81,3.69),(-.25,1.83,4.42),(.4,1.78,5.79),
          (.29,1.64,6.39),(-.45,1.59,6.99),pole(6.1)]
    pts=list(map(Vector,[path[0]]+path+[path[-1]]))
    curve=[]
    for a,p,q,d in zip(pts,pts[1:],pts[2:],pts[3:]):
        for i in range(6):
            u=i/6
            curve.append(p+.5*u*((q-a)+u*((2*a-5*p+4*q-d)+u*(3*p-a-3*q+d))))
    curve.append(pts[-1])
    rings=[]
    for i,p in enumerate(curve):
        v=(curve[min(i+1,len(curve)-1)]-curve[max(i-1,0)]).normalized()
        n=v.cross(Vector((0,1,0))).normalized()
        rings.append([p+.122*(n*cos(t*tau/10)+v.cross(n)*sin(t*tau/10)) for t in range(10)])
    b.loft(rings,"rope")


def emblem(x,y,z,size,side):
    # Contorno marfil y cuerpo rojo de la nube.
    for k,c in [(1,"white"),(.84,"cloud")]:
        f=lambda a,h:(x-side*size*a,z+size*h*k)
        depth=y+side*(1-k)*.19
        b.plate([f(-1.13*k,-.39),f(-.62,.075*k),f(-.24,.2),f(.03,.16),f(.57,.06),
                 f(.93*k,.04),f(.61,-.27*k),f(.32,-.49*k),f(.04,-.495*k),f(-.43,-.21*k),f(-.69,-.19*k)],depth,.024,c)
        for a,h,r in [(.18,.27,.42),(.25,-.098,.47)]:
            b.tube((x-side*a*size,depth-.013,z+h*size),(x-side*a*size,depth+.013,z+h*size),r*size*k,c,32)
    for i,c in enumerate(["white","cloud"]):
        p=(x-side*(.098+i*.058)*size,y+side*(.056+i*.024),z+(.12+i*.052)*size)
        b.tube(p,(p[0],p[1]+side*.019,p[2]),.149*size,c,24)
def outfit():
    b.group("Cloak")
    b.part("Collar","Spine")
    def rim(w,d,h):
        return [(w*sin(t),-d*cos(t),h-.36*cos(t)) for t in (1.01+i*(tau-2.02)/32 for i in range(33))]
    # El cuello queda abierto por delante.
    rings=[[a,b1,c,d] for a,b1,c,d in zip(rim(1.35,1,6.14),rim(1.96,1.35,7.49),
           rim(1.86,1.25,7.51),rim(1.24,.94,6.16))]
    b.solid(sum(rings,[]),[(i+j,i+(j+1)%4,i+4+(j+1)%4,i+4+j) for i in range(0,128,4) for j in range(4)]+[(0,1,2,3),(131,130,129,128)],["cloth","ink","red","ink"]*32+["ink","ink"])
    b.part("Coat","Spine")
    b.block(0,0,5.32,3.09,1.93,3.19,"cloth",.098)
    emblem(0,.991,4.94,1.05,1)
    b.plate([(-.89,6.94),(.89,6.94),(0,4.96)],-.99,.04,"skin")
    b.block(0,0,6.97,1.8,2.11,.61,"ink",.14)
    b.block(0,-1.09,6.98,1.11,.09,.41,"dark",.04)
    b.block(0,-1.14,6.98,1.04,.04,.35,"steel",.017)
    for s in [-1,1]:
        for z in (6.88,7.08): dot(.435*s,-1.18,z,.028,"dark")
        b.block(.063*s,-1.18,6.98,.038,.026,.25,"ink")
        stroke([(s*.39,-1.06,6.76),(0,-1.06,6.14)],.019,"rope")
        b.plate([(0,4.68),(.08*s,4.67),(1.14*s,6.9),(.91*s,6.96)],-1.036,.03,"red")
        b.plate([(0,4.84),(.08*s,4.84),(.15*s,3.72),(0,3.72)],-1.04,.04,"red")
    b.block(0,-1.199,6.98,.37,.02,.026,"ink")
    for i,(r,c) in enumerate([(.19,"ink"),(.158,"steel"),(.126,"dark")]):
        dot(0,-1.07-i*.025,6.01,r,c)
    stroke([(0,-1.15,6.11),(-.095,-1.15,5.95),(.095,-1.15,5.95),(0,-1.15,6.11)],.016,"white")
    b.part("Panels",lambda p:{"Mantle" if p.y<0 else "Mane":1})
    for s in [-1,1]:
        for face in [-1,1]:
            b.plate([(0,3.81),(s*1.54,3.81),(s*2.09,1.14),(s*1.8,1.08),(s*.24 if face<0 else 0,1.02)],face*.91,.14,"cloth")
            emblem(1.31*s,face*1.008,1.95,.56,face)
        b.plate([(0,3.8),(s*.15,3.8),(s*.43,1.03),(s*.24,1.03)],-1.018,.038,"red")
    for s,side in SIDES:
        b.part("Side"+side,leg_skin(side))
        b.block(s*1.77,0,2.45,.16,1.77,2.68,"cloth",.035,skew=-s*.20)
        b.part("Sleeve"+side,arm_skin(side),arm_bind(s))
        x=s*2.285
        b.block(x,0,5.25,1.525,1.73,3.44,"cloth",.13,cuts=(4.76,5.16,5.55))
        b.block(x,0,3.72,1.53,1.74,.13,"red",.04)
        for face in (-1,1):
            emblem(x,face*.89,4.23,.61,face)

        b.part("Wraps"+side,leg_skin(side))
        for i in range(4):
            z=.77+i*.185
            b.block(leg_x(s,z),0,z,1.51,1.51,.18,"bone",.05,tilt=.04*s,skew=-s*.088)
        b.block(s*.89,0,2.48,1.588,1.57,2.16,"pants",.09,skew=-s*.088,cuts=(1.68,1.95,2.2))
        b.part("Foot"+side,"Foot"+side)
        b.block(s*1.08,-.11,.14,1.55,1.86,.28,"sole")
        b.block(s*1.08,-.08,.475,1.515,1.76,.516,"shoe")
        for i in range(5):
            b.block(s*(.66+i*.207),-.94,.36,.206,.33,.245-i*.014,"skin",.077)

assert bpy.app.background
out.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
b=Builder(out,palette)
# Los controles secundarios mueven las dos caras del faldón.
bpy.context.view_layer.objects.active=b.rig
bpy.ops.object.mode_set(mode="EDIT")
for name,s in [("Mantle",-1),("Mane",1)]:
    ctrl=b.rig.data.edit_bones[name]
    ctrl.parent=b.rig.data.edit_bones["Root"]
    ctrl.head=(0,s*.94,4.065)
    ctrl.tail=(0,s*.94,1.82)
bpy.ops.object.mode_set(mode="OBJECT")
body(b)
weapon()
head()

outfit()

b.finish()
for poly in bpy.data.objects["Head"].data.polygons:
    poly.use_smooth=True
configure()
display_pose(b.rig)
for sign,suffix in SIDES:
    arm=b.rig.pose.bones["UpperArm"+suffix]
    q=arm.bone.matrix_local.to_quaternion()
    arm.rotation_quaternion=q.inverted() @ Quaternion((0,1,0),sign*pi/2) @ q
bpy.context.view_layer.update()
bpy.ops.wm.save_as_mainfile(filepath=str(out/"Hidan.blend"),compress=True)
for p in b.rig.pose.bones:
    p.matrix_basis=Matrix.Identity(4)
bpy.context.view_layer.update()
bpy.ops.export_scene.fbx(filepath=str(out/"Hidan.fbx"),axis_forward="Z",axis_up="Y",
    apply_scale_options="FBX_SCALE_UNITS",add_leaf_bones=False,bake_anim=False,
    path_mode="COPY",embed_textures=True,use_triangles=True,use_mesh_modifiers=False)
bpy.ops.export_scene.gltf(filepath=str(out/"Hidan.glb"),export_format="GLB",export_animations=False)



"""Vistas de revisión con el modelo deformado y su atlas real."""
import math
import sys
from pathlib import Path
import bpy
from mathutils import Vector

folder = out
sc = bpy.context.scene
cam = bpy.data.cameras.new("Review")
camera = bpy.data.objects.new("Review",cam)
sc.collection.objects.link(camera)
sc.camera = camera
cam.type = "ORTHO"
sc.world = bpy.data.worlds.new("Studio")
sc.world.color = (.75,.79,.82)
sc.display.shading.background_type = "WORLD"
sc.display.shading.studio_light = "paint.sl"
sc.display.render_aa = "8"
sc.render.resolution_percentage = 100
sc.render.resolution_x = 540
sc.render.resolution_y = 720
sc.render.image_settings.file_format = "PNG"
sc.render.image_settings.color_mode = "RGB"

def view(name,angle,elev=.09,height=5.23,scale=11.81,render=True):
    axis = Vector((math.sin(angle),-math.cos(angle),elev)).normalized()
    camera.location = axis*23+Vector((0,0,height))
    camera.rotation_euler = (-axis).to_track_quat("-Z","Y").to_euler()
    cam.ortho_scale = scale
    sc.render.filepath = str(folder/(name+".png"))
    if render:
        bpy.ops.render.render(write_still=True)


display_pose(b.rig)
for sign,suffix in SIDES:
    arm=b.rig.pose.bones["UpperArm"+suffix]
    q=arm.bone.matrix_local.to_quaternion()
    arm.rotation_quaternion=q.inverted() @ Quaternion((0,1,0),sign*pi/2) @ q
bpy.context.view_layer.update()
sc=bpy.context.scene
sc.display.shading.show_cavity=False
sc.display.shading.show_object_outline=True
for name,a,h,w in [("Face",0,7.99,3.15),("Profile",1.571,7.99,3.15),("Portrait",.55,7.99,3.15),("Front",0,4.78,12.5),("ThreeQuarter",-.51,4.78,12.5),("Back",math.pi,4.78,12.5)]:
    sc.render.resolution_x=620 if w<4 else 650
    sc.render.resolution_y=620 if w<4 else 660
    view(name,a,0,h,w)




