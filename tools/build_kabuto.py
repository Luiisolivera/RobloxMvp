"""Kabuto en modo sabio. Generar con Blender 5.3 en segundo plano."""
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from r6_body import *

out = ROOT / "art/Bosses/Kabuto"
palette = dict(skin="F6EEE5", shadow="C3B6AE", ink="191520", crack="524948",
               pants="5C4C61", crease="392D40", hair="F1F1F4", silver="C2C3C9",
               grey="88868C", eye="844F80", teeth="FFFFFD", red="C32932",
               rim="372F32", pearl="FDFBF9", highlight="E3BBEA", dark="2F222B")


def line(points, width, color="crack"):
    # Trazos afilados sobre las caras planas de la piel.
    pts = list(map(Vector, points))
    pairs = []
    for i, p in enumerate(pts):
        d = pts[min(i+1,len(pts)-1)] - pts[max(0,i-1)]
        r = Vector((-d.y,d.x)).normalized() * width * (.16 if i in (0,len(pts)-1) else 1)
        pairs.append((p+r,p-r))
    b.plate([p[0] for p in pairs]+[p[1] for p in reversed(pairs)], depth, .009, color)


def figure():
    global depth
    b.part("Torso", "Spine")
    b.block(0,0,5.39,3.14,1.78,3.16,"skin",.12)
    b.part("Waist","Root")
    b.block(0,0,3.54,3.16,1.8,.49,"pants",.08)
    b.part("Chest", "Spine")
    for s in (-1,1):
        def mark(points, w=.018):
            line([(x*s,z) for x,z in points], w)
        depth = -.9
        for points in [[(.2,5.32),(.82,5.31),(1.04,5.25),(.95,4.94),(.76,4.86),(.33,4.86)],
                       [(.96,5.06),(.94,4.53),(.75,4.34)],[(.55,5.49),(.95,5.75),(1.38,5.96)],
                       [(.3,5.93),(.61,6.06),(.72,6.28),(.99,6.43),(1.36,6.49)],
                       [(.99,6.43),(.94,6.62),(.99,6.83)],[(.69,6.27),(.48,6.36),(.38,6.5)]]:
            mark(points,.022)
        depth = .9
        mark([(.44,6.9),(.51,6.4),(.34,6.22),(.42,5.94),(.26,5.58),(.45,5.1),(.34,4.93),(.71,4.24)])
        mark([(.46,5.09),(.83,5.34),(.98,5.29),(1.36,5.62)])
        mark([(.86,5.33),(.76,5.65),(.81,5.88)])
    depth = -.9
    line([(0,5.1),(-.012,4.85),(0,4.53)],.021)
    for s,side in SIDES:
        x = s*2.46
        b.part("Arm"+side,arm_skin(side),arm_bind(s))
        b.block(x,0,5.21,1.75,1.83,3.47,"skin",.15,cuts=(3.83,4.12,4.8,5.15,5.54))
        b.part("Fissures"+side,arm_skin(side),arm_bind(s))
        cracks = [[(-.62,3.7),(-.49,4.1),(-.23,4.31),(-.33,4.67),(-.17,4.97),
                   (-.29,5.43),(.08,5.78),(.33,6.35),(.22,6.86)],
                  [(-.25,4.32),(-.01,4.19),(.11,3.9)], [(-.17,4.98),(.15,5.12),(.33,5.48),(.59,5.53)],
                  [(-.28,5.42),(-.54,5.54),(-.67,5.85)],[(.31,6.34),(.52,6.18),(.68,6.19)],
                  [(.34,5.47),(.37,5.91),(.26,6.04)],[(.69,4.33),(.54,4.64),(.6,4.87)]]
        for face in (-1,1):
            depth = face*.926
            for pts in cracks:
                line([(x+u*face, z if s*face>0 else 10.42-z) for u,z in pts],.019)
        for pts in cracks[:4]:
            q = [Vector((x+s*.884,u,10.42-z)) for u,z in pts]
            for p,d in zip(q,q[1:]):
                b.tube(p,d,.016,"crack",5)
        b.part("Leg"+side,leg_skin(side))
        b.block(s*.918,0,2.29,1.76,1.84,2.66,"pants",.125,skew=-s*.056,cuts=(1.38,1.78,2.18))
        depth = -.931
        line([(s*.56,1.89),(s*.94,1.68),(s*1.4,1.59)],.047,"crease")
        line([(s*1.43,1.6),(s*1.24,1.61),(s*1.17,1.52)],.025,"crease")
        b.part("Foot"+side,"Foot"+side)
        x = s*.992
        b.block(x,-.03,.52,1.76,1.85,1.04,"skin",.105)
        for depth in (-.966,.907):
            for pts in [[(-.51,.12),(-.39,.37),(-.18,.48),(-.24,.74),(-.16,.98)],
                        [(-.17,.49),(.04,.32),(.1,.15)],[(.69,.28),(.35,.52),(.29,.76),(.37,.97)],
                        [(.33,.51),(.21,.34),(.07,.32)]]:
                line([(x+s*u,z) for u,z in pts],.016)


def ellipse(x,y,z,w,d,n=32,exponent=1):
    def f(q):
        return math.copysign(abs(q)**exponent,q)
    return [(x+w*f(sin(i*tau/n)),y-d*f(cos(i*tau/n)),z) for i in range(n)]


def face():
    global depth
    b.group("Expression")
    b.part("Head","Head")
    b.loft([ellipse(0,0,z,w,d,40,.66) for z,w,d in [
        (6.86,.32,.46),(6.95,.75,.85),(7.11,.98,.98),(7.35,1.11,1.09),
        (7.74,1.2,1.125),(8.35,1.21,1.13),(8.94,1.12,1),(9.26,.75,.69)]],"skin")
    b.part("Ears","Head")
    for s in (-1,1):
        rings = []
        for x,y,z,r,h in [(1.07,-.1,8.39,.24,.39),(1.43,-.26,8.52,.15,.31),
                          (1.81,-.29,8.76,.09,.17),(2.02,-.28,8.98,.01,.015)]:
            rings.append([(s*x,y+r*cos(t*tau/12),z+h*sin(t*tau/12)) for t in range(12)])
        b.loft(rings,"skin")
        b.plate([(s*x,z) for x,z in [(1.26,8.29),(1.58,8.46),(1.86,8.82),(1.4,8.61)]],-.436,.01,"shadow")
    b.part("Smile","Head")
    def patch(pts,y,color):
        b.plate(pts,y,.012,color)
    def lips(w,base,h,arc,y,c):
        def point(i,lower):
            u=i/12
            return (u*w,base+arc*u*u-(h*(1-u**4) if lower else 0))
        patch([point(i,False) for i in range(-12,13)]+[point(i,True) for i in range(11,-12,-1)],y,c)
    lips(.515,7.397,.146,.113,-1.112,"ink")
    lips(.403,7.36,.073,.077,-1.127,"teeth")
    b.part("Eyes","Head")
    for s in (-1,1):
        def eye(pts,y,c):
            patch([(s*x,z) for x,z in pts],y,c)
        eye([(.105,8.1),(.27,8.42),(.61,8.52),(.97,8.32),(.885,7.98),(.42,7.91),(.23,7.96)],-1.142,"grey")
        eye([(.205,8.02),(.33,8.18),(.55,8.24),(.79,8.22),(.96,8.12),(.8,7.99),(.56,7.956),(.31,7.96)],-1.163,"eye")
        eye([(.178,7.965),(.27,8.18),(.47,8.269),(.78,8.24),(.977,8.11),(.64,8.13),(.42,8.11)],-1.181,"ink")
        eye([(.19,8.16),(.38,8.4),(.61,8.47),(.825,8.42),(.52,8.405)],-1.178,"ink")
        eye([(.33,7.993),(.64,8.006),(.73,8.03),(.65,7.983)],-1.179,"highlight")
    b.part("Glasses","Head")
    for s in (-1,1):
        rings=[]
        for i in range(41):
            a=i*tau/40
            rings.append([((.532+(.403+.031*cos(t))*cos(a))*s,-1.223+.031*sin(t),
                          7.99+(.395+.031*cos(t))*sin(a)) for t in (j*tau/7 for j in range(7))])
        b.loft(rings,"ink")
        b.tube((s*.93,-1.223,8.1),(s*1.29,-.24,8.37),.032,"ink",7)
    depth=-1.232
    line([(-.19,7.986),(-.08,8.032),(0,8.04),(.08,8.032),(.19,7.986)],.034,"ink")


def hair():
    b.group("SilverHair")
    b.part("Crown","Head")
    rings = []
    for w,d,z,drop in [(1.29,1.23,8.70,1.57),(1.435,1.335,8.96,.86),
                       (1.39,1.28,9.27,.34),(1.22,1.16,9.59,.16),(.91,.89,9.849,.05),
                       (.52,.54,9.988,0),(.17,.2,10.025,0)]:
        rings.append([(x,y+.08,h-drop*min(1,max(0,(y/d+.77)*1.41))) for x,y,h in ellipse(0,0,z,w,d,48,.84)])
    b.loft(rings,["silver","hair","hair","hair","hair","hair"])
    # Cada mechón se afila y sigue la curva de la cabeza.
    def lock(angle, half, end, sweep, radius, front=False):
        a=math.radians(angle)
        rings=[]
        for t,w,r in [(0,.49,.75),(.23,.92,1.18),(.44,1,1.38),(.69,.73,1.49),(.87,.39,1.51),(1,.015,radius)]:
            z=9.78-(9.78-end)*(t**1.24)
            if front:
                z=9.78-(9.78-end)*t
            u=a+math.radians(sweep)*t*t
            n=Vector((sin(u),-cos(u),0))
            v=Vector((cos(u),sin(u),0))
            p=Vector((0,.08,z))+n*(r-(.055 if front else 0))
            rings.append([p+v*(l*half*w)+n*(k*w) for l,k in [(-1,-.085),(-.51,.049),(.19,.112),(.75,.034),(1,-.08),(.12,-.31)]])
        b.loft(rings,["hair","hair","hair","silver","silver"])
    global crown_count
    crown_count=len(b.parts["Crown"][2])
    for angle,half,end,sweep,r in [(-47,.42,7.84,-11,1.57),(47,.42,7.79,10,1.55),
                                  (-27,.432,8.19,-16,1.57),(28,.42,8.39,-14,1.51),
                                  (-6,.47,7.94,10,1.55)]:
        lock(angle,half,end,sweep,r,True)
    for s,side in SIDES:
        
        for a,w,z,k,r in [(79,.36,7.42,12,1.74),(67,.4,6.99,-4,1.6),(53,.325,7.3,-7,1.53)]:
            lock(a*s,w,z,k*s,r)
    
    for i in range(11):
        lock(96+i*16.8,.415,7.08+.24*cos(i*2.4),7*sin(i*4),1.55+.16*cos(i*3))


def scales():
    # Voronoi periódico en la circunferencia. Tres bandas conservan resolución en el lomo.
    image = next(n.image for n in b.mat.node_tree.nodes if n.type=="TEX_IMAGE")
    data = np.empty(1024*1024*4,dtype=np.float32)
    image.pixels.foreach_get(data)
    data=data.reshape(1024,1024,4)
    rng=np.random.default_rng(52)
    seeds=rng.uniform(-.225,.225,(8,53,2))
    for strip in range(3):
        y,x=np.mgrid[-8:248,-12:1012]
        x=(x+.5)*.016+16*strip
        y=(y+.5)*8/240
        first=second=np.full_like(x,100)
        for dj in range(-1,2):
            j=np.floor(y+.5).astype(int)+dj
            for di in range(-1,2):
                i=np.floor(x+.5-.5*(j%2)).astype(int)+di
                offset=seeds[j%8,i+2]
                dist=np.hypot(x-i-.5*(j%2)-offset[:,:,0], y-j-offset[:,:,1])
                second=np.minimum(second,np.maximum(first,dist))
                first=np.minimum(first,dist)
        edge=np.clip((second-first-.009)*21,0,1)
        tone=.994-.104*first+.055*np.exp(-((second-first-.089)*14)**2)
        rgb=np.array([.966,.937,.9])*tone[:,:,None]
        rgb=.27+(rgb-.27)*edge[:,:,None]
        data[256+strip*256:512+strip*256,:,:3]=((rgb.clip(0,1)+.055)/1.055)**2.4
    tex=bpy.data.images.new("Scales",1024,1024,alpha=False,float_buffer=True)
    tex.pixels.foreach_set(data.ravel())
    tex.filepath_raw=str(out/"Outfit.png")
    tex.file_format="PNG"
    tex.save()
    image.unpack(method="REMOVE")
    image.reload()
    image.pack()
    bpy.data.images.remove(tex)


def serpent():
    b.group("WhiteSerpent")
    # Curva continua desde el extremo ventral, por la espalda, hasta el hocico.
    keys = [
        (-1.19,-1.43,3.53,.123),(-.95,-1.53,3.75,.34),(-.41,-1.55,3.94,.57),
        (.35,-1.52,3.94,.64),(1.25,-1.39,3.54,.63),(2.03,-.89,2.93,.59),
        (2.22,-.13,2.66,.56),(2.02,.71,2.58,.57),(1.34,1.29,2.43,.576),
        (.26,1.51,2.24,.589),(-.93,1.43,2.35,.59),(-1.86,1.13,2.77,.6),
        (-2.16,.94,3.31,.6),(-2.05,1.24,3.89,.619),(-1.9,1.54,4.27,.64),
        (-1.88,1.66,4.76,.63),(-1.84,1.67,5.32,.63),(-1.57,1.64,5.91,.636),
        (-.66,1.66,6.49,.66),(.65,1.7,7.01,.66),(1.69,1.67,7.85,.68),
        (2.27,1.43,9.07,.73),(2.13,.93,10.11,.746),(1.33,.34,10.78,.738),
        (.31,-.26,11.053,.72),(-.95,-.76,10.986,.735),(-2.04,-1.015,10.6,.75),
        (-2.69,-1.13,9.91,.78),(-2.81,-1.26,9.25,.875),
        (-2.718,-1.505,8.754,.755),(-2.56,-1.79,8.291,.556),(-2.49,-1.939,8.085,.337),
        (-2.46,-2.019,7.983,.115)]
    pts=list(map(Vector,[k[:3] for k in keys]))
    path=[pts[0]]+pts+[pts[-1]]
    curve=[]
    radii=[]
    for j,(a,p,q,d) in enumerate(zip(path,path[1:],path[2:],path[3:])):
        for i in range(5):
            t=i/5
            curve.append(p+.5*t*((q-a)+t*((2*a-5*p+4*q-d)+t*(3*p-a-3*q+d))))
            radii.append(keys[j][3]*(1-t)+keys[j+1][3]*t)
    curve.append(pts[-1])
    radii.append(keys[-1][3])
    n=Vector((0,-1,0))
    rings=[]
    sides=24
    for i,p in enumerate(curve):
        v=(curve[min(i+1,len(curve)-1)]-curve[max(0,i-1)]).normalized()
        n=(n-v*n.dot(v)).normalized()
        r=radii[i]
        rings.append([p+r*(n*cos(j*tau/sides)+v.cross(n)*sin(j*tau/sides)) for j in range(sides)])
    def weights(p):
        if p.y < 0 and p.z<5.2:
            return mix("Root","Mantle",min(.27,(-p.y-.38)*.22))
        if p.z>8.1:
            return mix("Spine","Mane",max(0,min(1,(-p.y+.58)*.6)))
        return mix("Root","Spine",(p.z-3.29)/2.13)
    b.part("Serpent",weights)
    b.loft(rings,"skin")
    _,_,faces,_,_,uvs=b.parts["Serpent"]
    dist=np.r_[0,np.cumsum([max(.023,(q-p).length) for p,q in zip(curve,curve[1:])])]
    limits=[0, min(range(len(dist)),key=lambda i:abs(dist[i]-dist[-1]/3)),
            min(range(len(dist)),key=lambda i:abs(dist[i]-2*dist[-1]/3)),len(dist)-1]
    idx=sides
    for strip,(lo,hi) in enumerate(zip(limits,limits[1:])):
        for i in range(lo,hi):
            for j in range(sides):
                for a,h in [(i,j),(i,j+1),(i+1,j+1),(i+1,j)]:
                    u=(dist[a]-dist[lo])/(dist[hi]-dist[lo])
                    uvs[idx]=((12+1000*u)/1024,(264+256*strip+240*h/sides)/1024)
                    idx+=1
    # Ojos de rubí curvados sobre la cabeza de la serpiente.
    b.part("RubyEyes",weights)
    for s in (-1,1):
        for scale, color, off in [(1,"ink",.041),(.75,"red",.081)]:
            rows=[]
            for i in range(13):
                t=i/12
                a=145.45+5.95*(t-.5)*scale
                k=int(a)
                p=curve[k].lerp(curve[k+1],a-k)
                r=radii[k]+(a-k)*(radii[k+1]-radii[k])
                v=(curve[k+1]-curve[k-1]).normalized()
                axis=Vector((1,0,0))
                axis=(axis-v*axis.dot(v)).normalized()
                theta=s*(.76+(.5-t)*.29*scale)
                w=(.174*sin(t*pi)**.78+.005)*scale
                rows.append([p+(axis*sin(theta+u*w)+v.cross(axis)*cos(theta+u*w))*(r+off+h)
                             for u,h in [(-1,0),(0,.023),(1,0),(0,-.07)]])
            b.loft(rows,color)


def pose():
    for s,side in SIDES:
        arm=b.rig.pose.bones["UpperArm"+side]
        q=arm.bone.matrix_local.to_quaternion()
        arm.rotation_quaternion=q.inverted() @ Quaternion((0,1,0),s*pi/2) @ q
    bpy.context.view_layer.update()


def review():
    sc=bpy.context.scene
    cam=bpy.data.cameras.new("Review")
    camera=bpy.data.objects.new("Review",cam)
    sc.collection.objects.link(camera)
    sc.camera=camera
    cam.type="ORTHO"
    sc.world=bpy.data.worlds.new("Studio")
    sc.world.color=(.83,.845,.872)
    sc.display.shading.background_type="WORLD"
    sc.display.shading.studio_light="paint.sl"
    sc.display.shading.show_cavity=False
    sc.display.shading.object_outline_color=(.001,.001,.002)
    sc.display.render_aa="8"
    sc.render.resolution_percentage=100
    sc.render.image_settings.file_format="PNG"
    sc.render.image_settings.color_mode="RGB"
    for name,a,h,w in [("Front",0,5.9,13.1),("ThreeQuarter",-.55,5.9,13.1),
                       ("Back",pi,5.9,13.1),("Profile",1.571,5.9,13.1),("Face",0,8.49,4.29)]:
        axis=Vector((sin(a),-cos(a),0))
        camera.location=axis*23+Vector((0,0,h))
        camera.rotation_euler=(-axis).to_track_quat("-Z","Y").to_euler()
        sc.render.resolution_x=640 if w>5 else 720
        sc.render.resolution_y=900 if w>5 else 720
        cam.ortho_scale=w
        sc.render.filepath=str(out/(name+".png"))
        bpy.ops.render.render(write_still=True)


assert bpy.app.background
out.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
b=Builder(out,palette)
bpy.context.view_layer.objects.active=b.rig
bpy.ops.object.mode_set(mode="EDIT")
bones=b.rig.data.edit_bones
bones["Mane"].parent=bones["Spine"]
bones["Mane"].head=(-2,-1,10.6)
bones["Mane"].tail=(-2.46,-2,8)
bones["Mantle"].head=(1.7,-1,3.12)
bones["Mantle"].tail=(-1,-1.53,3.65)
bpy.ops.object.mode_set(mode="OBJECT")
figure()
face()
hair()
serpent()
scales()
b.finish()
for name in ("Head","Crown","Ears","Serpent"):
    for f in bpy.data.objects[name].data.polygons:
        f.use_smooth=name!="Crown" or f.index<crown_count or f.index%6 not in (3,4)
configure()
pose()
bpy.ops.wm.save_as_mainfile(filepath=str(out/"Kabuto.blend"),compress=True)
for p in b.rig.pose.bones:
    p.matrix_basis=Matrix.Identity(4)
bpy.context.view_layer.update()
bpy.ops.export_scene.fbx(filepath=str(out/"Kabuto.fbx"),axis_forward="Z",axis_up="Y",
    apply_scale_options="FBX_SCALE_UNITS",add_leaf_bones=False,bake_anim=False,
    path_mode="COPY",embed_textures=True,use_triangles=True,use_mesh_modifiers=False)
bpy.ops.export_scene.gltf(filepath=str(out/"Kabuto.glb"),export_format="GLB",export_animations=False)
pose()
review()

