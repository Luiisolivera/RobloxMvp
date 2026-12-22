"""Construye el maniquí reutilizable, el personaje y la pose para la galería en Blender."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parent))
from r6_body import *
from mathutils.geometry import tessellate_polygon

OUT = ROOT/"art/Bosses/Zabuza"
BASE = ROOT/"art/Gallery/R6Base"
palette = dict(neutral="A5B2C0",skin="E7C3AF",shadow="AD7967",ink="11111A",hair="24232D",
               tuft="32313B",shine="494855",cloth="2C3035",seam="41464D",pants="292C32",
               belt="191B22",band="353744",wrap="9DA5B8",light="B3BACC",dark="687289",
               white="FAF9F6",fold="D6D9E1",shade="AEB4C4",steel="818597",edge="E8EDF2",
               glint="A1A8B8",metal="505567",rivet="C1C6D0",iris="736A63",sole="14151B")


def clothes(b):
    b.group("02 | Outfit")
    b.part("Vest","Spine")
    b.plate([(-.51,6.96),(0,6.13),(.51,6.96)],-.764,.03,"ink")
    b.plate([(-.42,6.97),(0,6.25),(.42,6.97)],-.782,.025,"skin")
    for s in [-1,1]:
        b.block(1.442*s,-.717,5.4,.08,.086,2.77,"seam",.022)
        b.plate([(s*1.43,4.34),(s*1.37,4.68),(s*.43,4.36)],-.759,.015,"pants")
        b.plate([(s*1.40,4.53),(s*1.30,4.8),(s*.99,4.66)],-.76,.016,"seam")
    b.block(-.86,-.793,5.56,.36,.124,2.72,"belt",.025,skew=.027)
    b.block(-.86,-.856,5.57,.28,.065,2.64,"fold",.018,skew=.027)
    b.block(-.94,0,6.91,.335,1.68,.16,"white",.05)
    b.block(-.88,.778,5.56,.32,.098,2.68,"fold",.028)
    b.part("Sash","Root")
    b.block(0,0,3.83,3.20,1.69,.81,"belt",.09)
    b.block(0,0,4.06,3.28,1.77,.45,"pants",.065)
    b.block(0,0,3.835,3.235,1.755,.072,"ink",.02)
    b.block(-.9,-.91,4.06,.42,.14,.52,"belt",.03)
    b.block(-.9,-.991,4.09,.31,.04,.39,"metal",.02)
    b.block(-.9,-1.015,4.09,.23,.035,.29,"ink",.01)
    b.part("BeltTail",lambda p:mix("Root","Mantle",(4.05-p.z)/.53))
    b.block(-.965,-.994,3.375,.43,.155,1.39,"belt",.039,tilt=-.14,skew=.09,cuts=(3.25,3.64))
    b.block(-.969,-1.079,3.34,.31,.04,1.26,"cloth",.012,tilt=-.14,skew=.09,cuts=(3.25,3.64))
    for s,side in SIDES:
        b.part("Bracer"+side,arm_skin(side),arm_bind(s))
        x = s*SHOULDER
        # Una manga continua conserva las líneas al flexionar el antebrazo.
        rings,colors = [],[]
        for i in range(5):
            for dz in [0,.037,.184,.342]:
                z = 3.377+i*.364+dz
                rings.append([(x+u,v,z+.051*s*u) for u,v in
                              [(-.66,-.77),(.66,-.77),(.76,-.67),(.76,.67),
                               (.66,.77),(-.66,.77),(-.76,.67),(-.76,-.67)]])
                colors.append("ink" if dz==0 else ["wrap","wrap","light","wrap","light"][i])
        b.loft(rings,colors)
        b.block(x-.438*s,-.785,3.683,.385,.069,.33,"ink",.075,tilt=.095*s)
        b.block(x-.438*s,-.825,3.688,.307,.049,.242,"skin",.049,tilt=.095*s)
        b.part("ShinWrap"+side,leg_skin(side))
        b.block(leg_x(s,1),0,1.022,1.49,1.487,1.142,"ink",.06,skew=-s*.088)
        for i in range(4):
            z = .602+i*.27
            b.block(leg_x(s,z),0,z,1.522,1.514,.271,["dark","wrap","light","wrap"][i],.037,
                    tilt=s*-.086,skew=-s*.088)
        b.part("Shorts"+side,leg_skin(side))
        b.block(leg_x(s,2.515),0,2.515,1.59,1.58,1.982,"pants",.089,skew=-s*.088,
                tilt=s*.07,cuts=(1.78,2.18,3.14))
        b.block(leg_x(s,1.57),0,1.57,1.6,1.591,.085,"belt",.022,skew=-s*.088,tilt=s*.07)
        b.part("Sandal"+side,"Foot"+side)
        x = s*1.082
        b.block(x,-.16,.129,1.61,1.994,.258,"sole",.098)
        b.block(x,-.159,.246,1.583,1.971,.074,"seam",.025)
        b.block(x,.026,.397,1.55,1.588,.35,"belt",.098)
        b.block(x,-.686,.39,1.54,.411,.326,"ink",.09)
        for i in range(5):
            w = .302-.021*i
            b.block(x+s*(-.501+i*.257),-.916+.019*i,.354,w,.424-.03*i,.207-i*.013,"skin",.086)
        b.block(x,-.774,.473,1.44,.262,.17,"cloth",.065)


def face(b):
    b.group("03 | Portrait")
    b.part("Eyes","Head",lambda p:Vector((p.x,p.y,7.875+.79*(p.z-7.875))))
    for s in [-1,1]:
        def eye(pts,y,c):
            b.plate([(s*x,z) for x,z in pts],y,.012,c)
        eye([(.1,7.91),(.73,8.08),(.67,7.76),(.51,7.663),(.235,7.69)],-.944,"shadow")
        eye([(.103,7.91),(.695,8.04),(.632,7.778),(.515,7.701),(.272,7.717),(.164,7.787)],-.954,"ink")
        eye([(.153,7.89),(.635,8.002),(.584,7.809),(.495,7.752),(.279,7.769),(.19,7.805)],-.963,"white")
        for y,r,c in [(-.974,.113,"ink"),(-.984,.079,"iris"),(-.994,.058,"ink")]:
            b.tube((s*.384,y,7.873),(s*.384,y-.009,7.873),r,c,16)
        b.tube((s*.348,-1.006,7.927),(s*.348,-1.016,7.927),.026,"white",10)
        eye([(.072,7.956),(.169,7.916),(.696,8.087),(.592,8.104),(.169,7.981),(.11,8.037)],-1.024,"ink")
        eye([(.173,7.742),(.348,7.666),(.205,7.701)],-.959,"shadow")
        b.block(s*1.004,-.075,7.754,.215,.375,.442,"skin",.087)

    b.part("Hair","Head")
    b.block(0,.034,8.698,2.203,2.072,1.02,"hair",.304)
    b.block(0,.586,8.183,2.05,.93,1.155,"hair",.215)
    for s in [-1,1]:
        b.plate([(s*.739,8.37),(s*1.018,8.3),(s*.969,7.535),(s*.82,7.727)],-.677,.402,"hair")
    # Mechones de volumen variable para evitar una corona uniforme.
    def spike(x,y,z,dx,dy,dz,r,shade):
        base = Vector((x,y,z))
        axis = Vector((dx,dy,dz))
        u = Vector((dx,dy,0))
        if u.length < .01: u.x = 1
        u.normalize()
        v = Vector((-u.y,u.x,0))
        ring = [base+u*r*.93,base+v*r,base-u*r*.93,base-v*r,base+axis]
        b.solid(ring,[(3,2,1,0),(0,1,4),(1,2,4),(2,3,4),(3,0,4)],
                ["hair",shade,"hair","hair","hair"])
    for i in range(13):
        a = tau*i/13+.12
        spike(.745*cos(a),.72*sin(a),8.74,.562*cos(a),.524*sin(a),
              .49+.17*sin(i*4.25),.425,"tuft" if i%3 else "hair")
    for i in range(8):
        a = tau*i/8-.22
        spike(.481*cos(a),.48*sin(a),9.016,.39*cos(a)+.05,.36*sin(a),
              .526+.139*cos(i*3.75),.456,"tuft")
    spike(0,0,9.116,.153,.061,.629,.486,"tuft")
    b.part("Headband","Head")
    b.block(0,0,8.376,2.255,2.17,.531,"ink",.16,tilt=.096)
    b.block(0,0,8.369,2.276,2.188,.431,"band",.14,tilt=.096)
    b.block(.509,-1.098,8.42,.878,.101,.46,"ink",.049,tilt=.078)
    b.block(.509,-1.145,8.42,.79,.058,.397,"rivet",.028,tilt=.078)
    b.plate([(.198,8.243),(.322,8.615),(.543,8.63),(.406,8.261)],-1.178,.009,"glint")
    for x in [.193,.821]:
        for h in [-.097,.097]:
            z = 8.42+h+.078*(x-.509)
            b.tube((x,-1.17,z),(x,-1.191,z),.032,"metal",8)
    b.block(-1.10,.47,8.23,.42,.43,.459,"belt",.137)
    b.part("Ribbons",lambda p:mix("Head","Mane",(-p.x-1.1)/.64))
    for i in range(2):
        rings = []
        for j in range(11):
            t = j/10
            x = -1.16-t*(1.99-.19*i)
            y = .463+t*.55+.13*sin(t*6+i)
            z = 8.25-i*.155-.507*t-i*.451*t-.135*sin(5.75*t+i)
            rings.append([(x+u*.4,y+v,z+u) for u,v in [(-.111,-.05),(.111,-.05),(.111,.05),(-.111,.05)]])
        b.loft(rings,"band" if i else "belt")


def scarf(b):
    b.part("Mask","Head")
    for i,(z,h,r,c) in enumerate([(7.265,.536,1.086,"fold"),(7.44,.287,1.116,"white"),(7.139,.254,1.127,"white")]):
        rings = []
        for dz,cut in [(-h/2,.048),(-h/2+.052,0),(h/2-.052,0),(h/2,.048)]:
            ring = []
            for j in range(24):
                a = tau*j/24
                x,y = cos(a),sin(a)
                f = lambda v: math.copysign(abs(v)**.57,v)
                ring.append(((r-cut)*f(x),(r+.012-cut)*f(y),
                             z+dz+.045*sin(2*a+i)+.051*cos(3*a+i)))
            rings.append(ring)
        b.loft(rings,["shade",c,c])
    b.part("Cowl",lambda p:mix("Spine","Head",(p.z-6.83)/.49))
    for i in range(3):
        rings = []
        for dz,dr in [(-.151,-.053),(-.082,.02),(.077,.042),(.163,-.032)]:
            ring = []
            for j in range(32):
                a = tau*j/32
                front = max(0,-sin(a))
                z = 6.859+.14*i-(.466-.087*i)*front**5+.054*sin(3*a+i)+dz
                ring.append(((1.29-.036*i+dr)*cos(a),(1.096+.026*i+dr)*sin(a),z))
            rings.append(ring)
        b.loft(rings,["shade",["white","fold","white"][i],"white"])


def sword(b):
    b.group("04 | Weapon")
    origin = Vector((-2.273,1.985,8.465))
    across = Vector((.9,0,.436)).normalized()
    down = Vector((.436,.047,-.9)).normalized()
    depth = across.cross(down)
    def local(p):
        return origin+across*p.x+depth*p.y-down*p.z
    b.part("Cleaver","Spine",local)
    # Plano de la hoja con ojal pasante y muesca semicircular.
    outline = [(-.714,0),(-.714,7.59),(-.67,8.05),(-.413,8.995),
               (-.05,8.783),(.303,8.436),(.544,8.072),(.696,7.602),(.739,7.235),(.739,3.21)]
    for j in range(1,13):
        a = pi*j/12
        outline.append((.739-.639*sin(a),2.571+.639*cos(a)))
    outline += [(.739,0)]
    hole = [(.028+.352*cos(-tau*j/28),6.97+.352*sin(-tau*j/28)) for j in range(28)]
    rows = [[Vector((x,0,-v)) for x,v in ring] for ring in (outline,hole)]
    flat = sum(rows,[])
    tris = tessellate_polygon(rows)
    n = len(flat)
    faces,cols = [],[]
    for tri in tris:
        ids = [k if isinstance(k,int) else flat.index(k) for k in tri]
        for off in (0,n):
            faces.append(tuple(i+off for i in ids))
            cols.append("steel")
    for lo,hi in [(0,len(outline)),(len(outline),n)]:
        for i in range(lo,hi):
            j = i+1 if i+1<hi else lo
            faces.append((i,i+n,j+n,j))
            cols.append("metal" if lo==0 else "ink")
    b.solid([p+Vector((0,y,0)) for y in [-.117,.117] for p in flat],faces,cols)
    for sign in (-1,1):
        def mark(path,c,y=.12):
            b.plate([(x,-d) for x,d in path],sign*y,.003,c)
        cut = outline[3:]
        inset = [(x-.139,d-.076) for x,d in cut[1:6]]
        inset += [(.591,3.34)]
        for j in range(1,13):
            a = pi*j/12
            inset.append((.739-.775*sin(a),2.571+.775*cos(a)))
        inset.append((.591,0))
        mark(cut+inset[::-1],"edge",.129)
        mark([(-.712,3.434),(.61,4.648),(.61,5.041),(-.712,4.006)],"glint")
        mark([(-.712,3.301),(.61,4.515),(.61,4.571),(-.712,3.378)],"rivet")
        mark([(-.712,.13),(-.598,.13),(-.65,3.264)],"metal")
    b.block(0,0,.014,1.813,.52,.369,"ink",.073)
    b.block(0,0,.026,1.806,.539,.284,"glint",.061)
    b.tube((0,0,.19),(0,0,2.27),.162,"ink",12)
    for j in range(6):
        b.tube((0,0,.278+j*.324),(0,0,.528+j*.324),.172,"rivet" if j%2 else "steel",10)
    b.tube((0,0,.15),(0,0,.41),.232,"metal")
    b.tube((0,0,2.177),(0,0,2.54),.227,"metal")
    b.tube((0,0,2.483),(0,0,2.566),.23,"rivet")
    b.part("BackMount","Spine")
    b.block(-.92,1.117,5.497,1.217,.847,1.842,"belt",.09,skew=-.29)
    b.block(-.92,1.568,5.497,1.247,.277,1.708,"band",.071,skew=-.29)
    for i in [-1,1]:
        b.block(-.854-i*.262,1.809,5.504+i*.54,1.122,.592,.28,"metal",.044,tilt=.456,skew=-.46)


def save(b,folder,stem):
    b.finish()
    configure()
    display_pose(b.rig)
    bpy.ops.wm.save_as_mainfile(filepath=str(folder/(stem+".blend")),compress=True)


def export(b):
    # El archivo editable abre con los brazos abajo. Los intercambios salen en T.
    for p in b.rig.pose.bones:
        p.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    bpy.ops.export_scene.fbx(filepath=str(OUT/"Zabuza.fbx"),axis_forward="Z",axis_up="Y",
        apply_scale_options="FBX_SCALE_UNITS",add_leaf_bones=False,bake_anim=False,
        path_mode="COPY",embed_textures=True,use_triangles=True,use_mesh_modifiers=False)
    bpy.ops.export_scene.gltf(filepath=str(OUT/"Zabuza.glb"),export_format="GLB",export_animations=False)


if __name__=="__main__":
    if not bpy.app.background:
        raise RuntimeError("Ejecutar en segundo plano para proteger la escena abierta.")
    for folder in [BASE,OUT]:
        folder.mkdir(parents=True,exist_ok=True)
        bpy.ops.wm.read_factory_settings(use_empty=True)
        b = Builder(folder,palette if folder==OUT else dict(neutral="A5B2C0",skin="E7C3AF"))
        body(b,plain=folder==BASE)
        if folder==OUT:
            clothes(b)
            face(b)
            scarf(b)
            sword(b)
            save(b,folder,"Zabuza")
            export(b)
        else:
            save(b,folder,"R6Base")

