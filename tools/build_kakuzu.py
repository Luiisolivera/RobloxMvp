"""Kakuzu R6. Medidas de la cabeza tomadas de la vista frontal."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from r6_body import *

out=ROOT/"art/Bosses/Kakuzu"
palette=dict(skin="D6AA90",cloth="282836",pants="191821",ink="100E15",red="992E44",
    cloud="9C3045",white="FFF9F3",hood="ABA39C",mask="423F42",iris="B9C647",
    steel="CECBCD",dark="696369",shoe="2A2936",sole="161521",bone="F2F0F4")

def head():
    # Coordenadas del dibujo con origen horizontal en el centro del rostro.
    def pos(x,y,h):
        return (x/51,y/51,(472-h)/51)
    def layer(points,y,c):
        b.plate([(x/51,(472-h)/51) for x,h in points],y/51,.018,c)
    def line(points,y,r,c="ink"):
        for a,d in zip(points,points[1:]):
            b.tube(pos(a[0],y,a[1]),pos(d[0],y,d[1]),r/51,c,8)
    def dot(x,y,h,r,c):
        b.tube(pos(x,y+.6,h),pos(x,y-.6,h),r/51,c,18)
    def ring(w,d,h,peak=0):
        return [pos(w*sin(t),-d*cos(t),h-peak*max(0,cos(t))**3) for t in (i*tau/48 for i in range(48))]
    b.group("Hood and face")
    b.part("Head","Head")
    b.loft([ring(48,48,125),ring(54,55,104),ring(54,56,65)]+
           [ring(54*cos(t),56*cos(t),65-53*sin(t)) for t in (i*pi/24 for i in range(1,12))]+[ring(1,1,12)],"hood")
    b.part("Face","Head")
    b.loft([[pos(x,y,h) for x,y in [(-41,-30),(-41,-43),(-36,-50),(-29,-55),(-18,-58),(0,-59),(18,-58),(29,-55),(36,-50),(41,-43),(41,-30)]] for h in (119,74)],"skin")
    b.part("Headband","Head")
    # La banda sigue la c�pula en altura y se cierra por dentro.
    def band(t,inner):
        row=[]
        for j in range(48):
            a=j*tau/48
            f=max(0,cos(a))
            h=88-10*f**3-t*(25+32*f**3)
            scale=math.sqrt(1-(max(0,65-h)/53)**2)
            x=(57-inner)*sin(a)*scale
            d=(59-inner)*f*scale
            if f>0:
                d=max(d,(63-inner-.002*x*x-.09*max(0,abs(x)-30)**2)*scale)
                if h<46:
                    d-=.103*(46-h)
            else:
                d=(59-inner)*cos(a)
            row.append(pos(x,-d,h))
        return row
    rows=[band(t,0) for t in (0,.45,.68,.78,.88,.95,1)]+[band(1,10),band(.5,10),band(0,10)]
    b.solid(sum(rows,[]),[(i*48+j,i*48+(j+1)%48,(i+1)%10*48+(j+1)%48,(i+1)%10*48+j)
                          for i in range(10) for j in range(48)],"cloth")
    for y,w,h,c in [(-61,62,29,"ink"),(-63.5,59,26,"steel")]:
        b.block(*pos(0,y,61),w/51,.096,h/51,c,.056)
    for s in [-1,1]:
        for h in [53,61,69]:
            dot(s*25,-66,h,1.45,"dark")
            dot(s*25-.35,-66.8,h-.45,.56,"white")
    line([(-3,51),(-5,63),(-8,65),(-5,69)],-66,.77)
    line([(4,51),(3,60),(8,61),(4,70)],-66,.77)
    line([(-17,61),(17,60)],-67,.95)
    b.part("Gaze","Head")
    for s in [-1,1]:
        for y,c,pts in [(-59,"ink",[(5,87),(21,79),(33,80),(28,90),(21,93),(12,91)]),
                        (-60,"white",[(10,87),(22,82),(29,82),(26,89),(21,91),(14,90)])]:
            layer([(s*x,h) for x,h in pts],y,c)
        for i,(r,c) in enumerate([(5.15,"ink"),(4.05,"iris"),(1.85,"ink")]):
            dot(s*18,-61-i,86.3,r,c)
        dot(s*18-1.6,-64,85,.86,"white")
        layer([(s*x,h) for x,h in [(5,87),(19,78),(34,79),(32,83),(22,82),(10,88)]],-65,"ink")
    for p in b.parts["Gaze"][1]:
        x=abs(p.x*51)
        p.y=(-60.4+(p.y*51+59)*.32+.005*x*x)/51
    b.part("Mask","Head")
    for y,k,c in [(-59.6,0,"ink"),(-61,2,"mask")]:
        b.loft([[pos(x,d,h) for x,d in [(-w,-40),(-w,-54-k*.2),(-20,-61-k*.2),(0,-62),(20,-61-k*.2),(w,-54-k*.2),(w,-40)]] for h,w in [(124,40-k),(102+k,42-k)]],c)
        for p in b.parts["Mask"][1][-16:]:
            if p.z>7.1:
                p.z+=(12-abs(p.x*51)*.285-min(3,max(0,p.y*51+55)*.25))/51
            p.y-=k*.014
            if abs(p.x)<.001 and p.z>7.3:
                p.y+=.015
    dot(0,-64,107,5.6,"ink")
    dot(0,-65,107,4,"cloth")

def emblem(x,y,z,size,side):
    for i,(k,c) in enumerate([(1,"white"),(.885,"cloud")]):
        d=y+side*i*.031
        def p(a,h):
            return x-side*a*size,z+h*size
        b.plate([p(-1.08*k,-.09),p(-.28,.31*k),p(.48,0),p(-.33,-.35*k),p(-.79*k,-.27*k)],d,.025,c)
        for a,h,r in [(-.31,-.004,.34),(.24,.28,.4),(.54,-.05,.385),(.11,-.225,.438)]:
            u,v=p(a,h)
            b.tube((u,d-.014,v),(u,d+.014,v),size*(r-.066*i),c,24)

def outfit():
    b.group("Cloak")
    b.part("Collar","Spine")
    def rim(w,d,z):
        return [(w*sin(t),-d*cos(t),z-.09*cos(t)) for t in (i*tau/40 for i in range(40))]
    b.loft([rim(1.33,1.14,6.21),rim(1.55,1.4,7.07),rim(1.5,1.39,7.13),
            rim(1.43,1.32,7.12),rim(1.27,1.09,6.3)],["cloth","ink","red","ink"])
    b.plate([(-.34,6.16),(-.15,6.16),(-.15,7.03),(-.34,7.03)],-1.4,.034,"red")
    for p in b.parts["Collar"][1][-8:]:
        p.y+=.30*(7.03-p.z)
    b.part("Coat","Spine")
    b.block(0,0,5.32,3.09,1.93,3.19,"cloth",.098)
    for s in [-1,1]: emblem(.08,s*.986,4.43,.91 if s<0 else 1.13,s)
    b.block(-.24,-1.052,5.09,.23,.037,2.83,"ink",.012)
    b.block(-.24,-1.078,5.09,.171,.03,2.83,"red",.01)
    b.part("Panels",lambda p:{"Mantle" if p.y<0 else "Mane":1})
    for s in [-1,1]:
        for face in [-1,1]:
            b.plate([(-.24,3.81),(s*1.54,3.81),(s*2.09,1.14),(s*1.8,1.08),(-.24+s*.28,1.02)],face*.91,.14,"cloth")
            emblem(1.29*s,face*1.008,2.21,.49,face)
        b.plate([(-.24,3.8),(-.24+s*.085,3.8),(-.24+s*.42,1.03),(-.24+s*.28,1.03)],-1.01,.038,"red")
    for s,side in SIDES:
        b.part("Side"+side,leg_skin(side))
        b.block(s*1.77,0,2.45,.16,1.77,2.68,"cloth",.035,skew=-s*.20)
        b.part("Sleeve"+side,arm_skin(side),arm_bind(s))
        b.block(s*2.285,0,5.8,1.525,1.73,2.34,"cloth",.13,cuts=(4.76,5.16,5.55))
        b.block(s*2.285,0,4.05,1.415,1.46,.27,"cloth",.04)
        x=s*2.285
        b.block(x,-.721,4.4,.023,.02,.46,"ink",.004)
        for h in (4.26,4.44,4.51,4.59):
            b.block(x,-.736,h,.16,.022,.024,"ink",.005,tilt=.13)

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
del b.parts["Head"]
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
bpy.ops.wm.save_as_mainfile(filepath=str(out/"Kakuzu.blend"),compress=True)
for p in b.rig.pose.bones:
    p.matrix_basis=Matrix.Identity(4)
bpy.context.view_layer.update()
bpy.ops.export_scene.fbx(filepath=str(out/"Kakuzu.fbx"),axis_forward="Z",axis_up="Y",
    apply_scale_options="FBX_SCALE_UNITS",add_leaf_bones=False,bake_anim=False,
    path_mode="COPY",embed_textures=True,use_triangles=True,use_mesh_modifiers=False)
bpy.ops.export_scene.gltf(filepath=str(out/"Kakuzu.glb"),export_format="GLB",export_animations=False)



"""Vistas de revisión con el modelo deformado y su atlas real."""
import math
import sys
from pathlib import Path
import bpy
from mathutils import Vector

folder = Path(__file__).resolve().parents[1]/"art/Bosses/Kakuzu"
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
for name,a,h,w in [("Face",0,7.99,3.15),("Profile",1.571,7.99,3.15),("Portrait",.55,7.99,3.15),("Front",0,4.55,9.86),("ThreeQuarter",.68,4.55,9.86),("Back",math.pi,4.55,9.86)]:
    sc.render.resolution_x=620 if w<4 else 495
    sc.render.resolution_y=620 if w<4 else 660
    view(name,a,0,h,w)


