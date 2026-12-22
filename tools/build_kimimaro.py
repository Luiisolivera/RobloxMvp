"""Construye a Kimimaro con el rig compartido de la galería."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from r6_body import *

out = ROOT/"art/Bosses/Kimimaro"
palette = dict(skin="FFDBB2",pants="51443E",cloth="E6E1EA",trim="FAF5FA",shade="ADA5B6",
    ink="241F2B",red="BB3031",green="8AC47F",white="FFFFFF",hair="FFF9E8",ash="DCD5C4",
    cord="B69BC3",dark="705979",light="CCB5D5",bone="FFFCEB",shoe="555348",sole="302D2A")

def disc(x,y,z,r,c,n=24):
    b.tube((x,y,z),(x,y-.014,z),r,c,n)

def mask():
    b.part("Expression","Head")
    for s,_ in SIDES:
        def line(points,y,c):
            b.plate([(s*x,z) for x,z in points],y,.012,c)
        line([(.13,7.86),(.72,7.99),(.68,7.72),(.48,7.67),(.25,7.69)],-.944,"ink")
        line([(.21,7.84),(.68,7.94),(.63,7.76),(.46,7.71),(.28,7.73)],-.957,"white")
        for i,(r,c) in enumerate([(.118,"ink"),(.098,"green"),(.054,"ink")]):
            disc(s*.456,-.967-i*.016,7.835,r,c)
        disc(s*.42,-1.017,7.864,.025,"white",10)
        line([(.12,7.89),(.73,8.04),(.67,7.924),(.22,7.815)],-1.038,"ink")
        line([(.09,7.965),(.64,8.17),(.68,8.15),(.18,7.94)],-.955,"ink")
        disc(s*.195,-.94,8.33,.081,"ink")
        disc(s*.195,-.957,8.33,.057,"red")
    b.plate([(-.19,7.235),(-.09,7.285),(.12,7.28),(.19,7.24),(0,7.25)],-.95,.014,"ink")
    b.plate([(-.04,7.48),(0,7.52),(.022,7.47)],-.95,.012,"shade")

def hair():
    b.group("Ivory hair")
    b.part("Crown","Head")
    def ring(z,r):
        return [(r*sin(t*tau/32),-.99*r*cos(t*tau/32),z) for t in range(32)]
    b.loft([ring(z,r) for z,r in [(8.56,1.23),(8.76,1.21),(9,1.1),(9.2,.88),(9.35,.54),(9.41,.21)]],"hair")
    seam=[(.02,-1.222,8.56),(-.123,-1.212,8.75),(.11,-1.141,8.925),(-.09,-1.027,9.07),(.09,-.864,9.21),(-.04,-.54,9.36)]
    for a,d in zip(seam,seam[1:]):
        b.tube(a,d,.019,"pants",6)
    for j in range(-6,7):
        a = j*.38
        b.part("Lock%02d"%(j+6),"Head")
        end = 6.22+.55*abs(sin(a))+.22*(abs(j)%2)
        rings=[]
        for z,r,w,h,shift in [(9.19,.74,.23,.14,0),(8.85,1.02,.32,.21,0),(8.37,1.075,.35,.2,0),
                              (7.22,1.13,.34,.18,.015),(end+.35,1.16,.23,.13,.04),(end,1.19,.009,.009,.085)]:
            angle=a+shift
            rings.append([((r+h*cos(t*pi/4))*sin(angle)+w*sin(t*pi/4)*cos(angle),
                           (r+h*cos(t*pi/4))*cos(angle)-w*sin(t*pi/4)*sin(angle),z) for t in range(8)])
        b.loft(rings,"hair" if j%3!=1 else "ash")
    for s,side in SIDES:
        b.part("Fringe"+side,"Head")
        for k in range(2):
            rings=[]
            for z,x,y,w in [(9.22,.34,-.59,.21),(8.83,.69,-.84,.34),(8.42,.87,-.92,.235),(7.42,.92,-.98,.19),(6.97,.92,-1,.135),(6.52,.76,-1.05,.008)]:
                rings.append([(s*(x+k*.221+w*cos(t*pi/4)),y+.23*k+.72*w*sin(t*pi/4),z+k*.23*(9.22-z)) for t in range(8)])
            b.loft(rings,"hair")
    b.part("HairWrap","Head")
    for i in range(6):
        b.tube((-.833,-1.153,6.43+i*.125),(-.833,-1.153,6.555+i*.125),.093,"ink" if i%2 else "red",10)

def outfit():
    b.group("Kimono")
    b.part("Lapels","Spine")
    b.plate([(-.98,6.95),(.98,6.95),(0,5.76)],-.765,.021,"skin")
    for s in [-1,1]:
        for w,y,c in [(.23,-.79,"shade"),(.18,-.81,"trim")]:
            x,z = (-1.14,4.35) if s==1 else (.21,5.55)
            b.plate([(s-w,6.94),(s+w,6.94),(x+w,z),(x-w,z)],y-.05*s,.022,c)
    b.part("Apron",lambda p:{"Mantle" if p.y<0 else "Mane":1})
    for s in [-1,1]:
        b.plate([(-1.24,4.06),(1.24,4.06),(.87,1.82),(-.87,1.82)],s*.91,.12,"cloth")
    disc(0,-.98,2.82,.535,"ink",40)
    disc(0,-1,2.82,.5,"bone",40)
    for s in [-1,1]:
        disc(s*.08,-1.025,2.82+s*.25,.061,"ink",12)
        disc(s*.08,-1.044,2.82+s*.25,.026,"bone",10)
        for i in range(12):
            p=lambda t:(.19*s*sin(t*pi),-1.038,2.82+s*t*.5)
            b.tube(p(i/12),p((i+1)/12),.019,"ink",6)
    for s,side in SIDES:
        b.part("Sleeve"+side,arm_skin(side),arm_bind(s))
        b.block(s*2.27,0,5.395,1.53,1.61,3.17,"cloth",.13,cuts=(4.05,4.47,4.85,5.16,5.55))
        b.block(s*2.27,0,3.87,1.56,1.64,.14,"shade",.036)
        b.part("BoneBlade"+side,"Hand"+side,arm_bind(s))
        b.loft([[(s*(x+r*cos(t*pi/4)),.68*r*sin(t*pi/4),z) for t in range(8)]
                for z,x,r in [(3.55,2.24,.17),(3.28,2.28,.235),(3.13,2.34,.177),(3.03,2.36,.225),(2.84,2.41,.163),(1.44,2.86,.113),(.69,3.08,.007)]],"bone")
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

def cord():
    b.group("Braided belt")
    b.part("Belt","Root")
    def segment(a,d,r,c="cord"):
        a,d=Vector(a),Vector(d)
        v=(d-a).normalized()
        u=v.orthogonal().normalized()
        w=v.cross(u)
        b.loft([[a.lerp(d,t)+r*k*(u*cos(i*pi/6)+w*sin(i*pi/6)) for i in range(12)]
                for t,k in [(-.12,.77),(.06,.96),(.48,1),(.85,.98),(1.12,.76)]],["dark",c,c,c])
    path=[(1.62*math.copysign(abs(sin(i*pi/10))**.6,sin(i*pi/10)),1.035*math.copysign(abs(cos(i*pi/10))**.6,cos(i*pi/10)),4.17) for i in range(21)]
    for a,d in zip(path,path[1:]):
        segment(a,d,.451)
    b.part("ButterflyKnot","Spine")
    for s,_ in SIDES:
        pts=[(s*x,y,z) for x,y,z in [(0,1.7,4.8),(.6,1.62,4.97),(1.16,1.48,5.26),(1.57,1.36,5.73),(1.8,1.26,6.31),(2,1.22,6.93),(2.13,1.18,7.52),(2.29,1.14,8.12)]]
        for a,d in zip(pts,pts[1:]):
            segment(a,d,.424,"light")
        segment((s*1.3,.88,4.22),(s*1.28,1.34,4.79),.46)
        segment((s*1.28,1.34,4.79),(s*.76,1.52,5.15),.45)
    segment((-.25,1.87,4.4),(.2,1.87,5.33),.584)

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
mask()
hair()
outfit()
cord()
b.finish()
configure()
display_pose(b.rig)
bpy.ops.wm.save_as_mainfile(filepath=str(out/"Kimimaro.blend"),compress=True)
for p in b.rig.pose.bones:
    p.matrix_basis=Matrix.Identity(4)
bpy.context.view_layer.update()
bpy.ops.export_scene.fbx(filepath=str(out/"Kimimaro.fbx"),axis_forward="Z",axis_up="Y",
    apply_scale_options="FBX_SCALE_UNITS",add_leaf_bones=False,bake_anim=False,
    path_mode="COPY",embed_textures=True,use_triangles=True,use_mesh_modifiers=False)
bpy.ops.export_scene.gltf(filepath=str(out/"Kimimaro.glb"),export_format="GLB",export_animations=False)


