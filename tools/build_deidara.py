"""Deidara sobre la base R6 con faldones independientes para la locomoción."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from r6_body import *

out=ROOT/"art/Bosses/Deidara"
palette=dict(skin="FFD3A0",cloth="2B2933",pants="191821",ink="100F19",red="B43340",
    cloud="AD2C3A",white="FFF6E4",gold="FFCE44",amber="D98B25",light="FFE581",
    steel="A7A5AF",dark="605D6B",blue="378BB9",shoe="45455D",sole="161521",bone="E5DFE3")

def dot(x,y,z,r,c):
    b.tube((x,y+.016,z),(x,y-.016,z),r,c,20)

def stroke(points,r,c):
    for a,d in zip(points,points[1:]):
        b.tube(a,d,r,c,8)

def head():
    b.group("Hair and face")
    b.part("Hair","Head")
    b.block(0,.4,8.03,2.12,1.24,1.85,"gold",.32)
    b.block(0,0,8.68,2.13,2.04,.78,"gold",.34)
    b.part("Headband","Head")
    b.block(0,0,8.28,2.2,2.13,.61,"ink",.14)
    b.block(0,-1.074,8.28,1.36,.082,.45,"dark",.036)
    b.block(0,-1.119,8.29,1.28,.04,.38,"steel",.018)
    for s in (-1,1):
        for z in (8.18,8.38): dot(.55*s,-1.15,z,.031,"dark")
        b.block(s*1.01,-.29,7.73,.21,.39,.49,"skin",.09)
    stroke([(-.29,-1.15,8.18),(-.18,-1.15,8.36),(-.035,-1.15,8.39),(.07,-1.15,8.32),(.02,-1.15,8.2),(-.13,-1.15,8.2),(-.13,-1.15,8.29),(-.05,-1.15,8.29)],.022,"ink")
    b.tube((-.46,-1.173,8.27),(.43,-1.173,8.31),.018,"ink")
    b.part("Expression","Head")
    b.plate([(-.79,7.92),(-.23,7.86),(-.25,7.65),(-.58,7.64)],-.948,.024,"ink")
    b.plate([(-.705,7.856),(-.26,7.815),(-.28,7.68),(-.565,7.675)],-.966,.019,"white")
    for i,(r,c) in enumerate([(.116,"ink"),(.092,"blue"),(.052,"ink")]):
        dot(-.45,-.99-.021*i,7.758,r,c)
    dot(-.481,-1.053,7.797,.024,"white")
    b.plate([(-.355,7.457),(.32,7.443),(.17,7.31),(-.15,7.32)],-.949,.018,"ink")
    b.plate([(-.29,7.432),(.26,7.42),(.13,7.345),(-.13,7.354)],-.967,.018,"white")
    b.part("Ponytail","Head")
    b.tube((0,.34,8.93),(0,.4,9.36),.32,"ink",20)
    # Los mechones siguen el arco hacia atrás y se estrechan en las puntas.
    def lock(path,color):
        rings=[]
        for i,(x,y,z,w,d) in enumerate(path):
            v=Vector(path[min(i+1,len(path)-1)][:3])-Vector(path[max(0,i-1)][:3])
            u=Vector((.78,.625,0)).cross(v).normalized()
            a=v.normalized().cross(u)
            rings.append([Vector((x,y,z))+w*u*cos(j*pi/6)+d*a*sin(j*pi/6) for j in range(12)])
        b.loft(rings,color)
    b.loft([[(.24+.39*sin(t)+.85*cos(t)*cos(a*pi/10),.92+.36*sin(t)+.81*cos(t)*sin(a*pi/10),9.74+.69*sin(t)) for a in range(20)]
            for t in [-1.49,-1.19,-.9,-.61,-.3,0,.3,.61,.9,1.19,1.49]],"gold")
    for i,(x,y,z) in enumerate([(1.87,1.92,10.1),(2.42,2.51,8.93),(2.29,2.65,7.59),(1.49,2.05,7.33),(.57,2.37,7.62)]):
        lock([(0,.39,9.24,.21,.22),(-.04,.57,9.63,.34,.37),(.17,.9,9.89,.36,.53),
              (.61,1.22,9.84-i*.085,.49,.69),(.59*x+.26,.65*y+.24,9.84+(z-9.84)*.32,.32,.44),
              (x,y,z,.012,.013)],"gold" if i!=3 else "amber")
    b.part("Fringe","Head")
    for x,z,w,c in [(.98,7.44,.27,"amber"),(.76,7.08,.31,"gold"),(.38,6.86,.41,"gold")]:
        y=-1.39+.38*(x-.38)
        b.loft([[(cx+r*cos(j*pi/6),cy+d*sin(j*pi/6),h) for j in range(12)]
            for cx,cy,h,r,d in [(x,y-.04,z,.012,.012),(x+.058,y,(z+8.39)/2,w*.79,.175),
            (x,y+.055,8.43,w,.25),(x-.09,y+.16,8.84,w,.29),(x-.19,-.82,9.04,w*.88,.32),
            (x-.29,-.38,9.07,w*.54,.27),(x-.32,-.13,8.94,.09,.11)]],c)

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
    b.block(0,0,6.99,2.84,2.31,.66,"cloth",.115)
    b.block(0,0,7.29,2.88,2.34,.09,"ink",.041)
    b.block(0,-1.163,7,.145,.04,.64,"red",.01)
    b.part("Coat","Spine")
    b.block(0,0,5.32,3.09,1.8,3.19,"cloth",.098)
    for s in [-1,1]: emblem(.07,s*.918,5.12,1.03,s)
    b.block(0,-1.035,5.27,.19,.063,3.12,"ink",.02)
    b.block(0,-1.076,5.27,.126,.03,3.12,"red",.01)
    b.part("Panels",lambda p:{"Mantle" if p.y<0 else "Mane":1})
    for s in [-1,1]:
        for face in [-1,1]:
            b.plate([(0,3.89),(s*1.52,3.89),(s*2.21,1.21),(s*1.86,1.32),(s*1.84,1.18),(s*(.32 if face<0 else 0),1.16)],face*.91,.14,"cloth")
            emblem(1.43*s,face*1.004,2.11,.52,face)
        b.plate([(0,3.87),(s*.08,3.87),(s*.43,1.17),(s*.3,1.17)],-1.013,.038,"red")
    for s,side in SIDES:
        b.part("Side"+side,leg_skin(side))
        b.block(s*1.84,0,2.55,.16,1.77,2.58,"cloth",.035,skew=-s*.25)
    for s,side in SIDES:
        b.part("Sleeve"+side,arm_skin(side),arm_bind(s))
        b.block(s*2.285,0,5.235,1.525,1.65,3.46,"cloth",.125,cuts=(3.89,4.18,4.76,5.16,5.55))
        b.block(s*2.285,0,3.595,1.52,1.64,.35,"red",.1)
        b.part("Wraps"+side,leg_skin(side))
        for i in range(4):
            z=.77+i*.185
            b.block(leg_x(s,z),0,z,1.47,1.47,.18,"bone",.05,tilt=.04*s,skew=-s*.088)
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
head()

outfit()

b.finish()
configure()
display_pose(b.rig)
bpy.ops.wm.save_as_mainfile(filepath=str(out/"Deidara.blend"),compress=True)
for p in b.rig.pose.bones:
    p.matrix_basis=Matrix.Identity(4)
bpy.context.view_layer.update()
bpy.ops.export_scene.fbx(filepath=str(out/"Deidara.fbx"),axis_forward="Z",axis_up="Y",
    apply_scale_options="FBX_SCALE_UNITS",add_leaf_bones=False,bake_anim=False,
    path_mode="COPY",embed_textures=True,use_triangles=True,use_mesh_modifiers=False)
bpy.ops.export_scene.gltf(filepath=str(out/"Deidara.glb"),export_format="GLB",export_animations=False)


