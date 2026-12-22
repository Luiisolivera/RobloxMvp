"""Eso: proyección UV de las vistas ortográficas y piezas cerradas R15. Blender 5.3."""
import sys
from pathlib import Path
from math import cos, sin, pi
sys.path.insert(0, str(Path(__file__).resolve().parent))
from r6_body import bpy, bmesh, Vector, ROOT, np, configure
from build_kabuto_r15 import armature, retarget
import apply_motion_to_character as library

out = ROOT / "art/Bosses/Eso/R15"
unit = 9 / 431
base = Vector((0, 0, 145 * unit))
layout = {}

def joint(name, parent, motor, x, top, bottom):
    layout[name] = (parent, motor, (x*unit, 0, (444-top)*unit), (x*unit, 0, (444-bottom)*unit))

joint("LowerTorso", "HumanoidRootNode", "Root", 0, 299, 256)
joint("UpperTorso", "LowerTorso", "Waist", 0, 256, 139)
joint("Head", "UpperTorso", "Neck", 0, 139, 34)
sides = [(1, "Left"), (-1, "Right")]
for sign, side in sides:
    joint(side+"UpperArm", "UpperTorso", side+"Shoulder", sign*95, 175, 229)
    joint(side+"LowerArm", side+"UpperArm", side+"Elbow", sign*95, 229, 284)
    joint(side+"Hand", side+"LowerArm", side+"Wrist", sign*95, 284, 312)
    joint(side+"UpperLeg", "LowerTorso", side+"Hip", sign*39, 299, 359)
    joint(side+"LowerLeg", side+"UpperLeg", side+"Knee", sign*39, 359, 417)
    joint(side+"Foot", side+"LowerLeg", side+"Ankle", sign*39, 417, 443)

colors = dict(skin="e9a06b", tan="d48656", ink="120e14", hair="573123", light="76462e",
              dark="321c15", pants="292638", shade="1b1926", white="edecef", grey="bbbcc4",
              gold="efb746", red="b5252d", wine="7b161c")

def material():
    # Atlas de juego: vistas en la parte superior y muestras para las piezas de relieve.
    source = bpy.data.images.load(str(out.parent/"Reference.png"))
    assert tuple(source.size) == (1536, 1024)
    pixels = np.empty(1536*1024*4, np.float32)
    source.pixels.foreach_get(pixels)
    atlas = np.ones((1024,1024,4), np.float32)
    atlas[:452] = pixels.reshape(1024,1536,4)[::-1][:452,:1024]
    for i, value in enumerate(colors.values()):
        atlas[480:544,i*64:i*64+64,:3] = np.array(list(bytes.fromhex(value))) / 255
    img = bpy.data.images.new("EsoAtlas",1024,1024,alpha=False)
    img.pixels.foreach_set(atlas[::-1].copy().ravel())
    img.filepath_raw = str(out/"EsoAtlas.png")
    img.file_format = "PNG"
    img.save()
    img.pack()
    mat = bpy.data.materials.new("Eso")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    shader = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.location = (-480,240)
    nodes.active = tex
    mat.node_tree.links.new(tex.outputs["Color"], shader.inputs["Base Color"])
    shader.inputs["Roughness"].default_value = .88
    return mat

class Piece:
    def __init__(self):
        self.vertices, self.faces, self.uv = [], [], []

    def loft(self, rings, paint):
        n = len(rings[0])
        offset = len(self.vertices)
        def face(ids, segment):
            self.faces.append([offset+i for i in ids])
            for i in ids:
                x,y,t = self.vertices[offset+i]
                uv = paint(x,y,t,segment) if callable(paint) else paint
                u,v = (32+64*list(colors).index(uv),512) if isinstance(uv,str) else uv
                self.uv.extend([u/1024, 1-v/1024])
        self.vertices.extend(p for ring in rings for p in ring)
        for k in range(len(rings)-1):
            for i in range(n):
                a,b = k*n+i,k*n+(i+1)%n
                face([a,b,b+n,a+n],i)
        face(list(range(n)),-1)
        face(list(range((len(rings)-1)*n,len(rings)*n)),-2)

    def box(self,x,y,t,w,d,h,paint,r=5,b=3):
        def ring(t,inset):
            result = []
            for j,(sx,sy) in enumerate([(-1,-1),(1,-1),(1,1),(-1,1)]):
                for k in range(4):
                    a = pi+(j+k/3)*pi/2
                    radius = r*(1-inset/min(w,d))
                    result.append((x+sx*(w/2-inset-radius)+radius*cos(a),
                                   y+sy*(d/2-inset-radius)+radius*sin(a),t))
            return result
        self.loft([ring(t,b),ring(t+b,0),ring(t+h-b,0),ring(t+h,b)],paint)

    def stud(self,x,y,t,r):
        for depth,rad,c in [(0,r,"ink"),(-1.3,r*.73,"gold")]:
            self.loft([[(x+rad*cos(i*pi/8),y+(-depth if y>0 else depth)+j,t+rad*sin(i*pi/8)) for i in range(16)]
                       for j in (1,-1)],c)

    def finish(self,name,rig,mat):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([(x*unit,y*unit,(299-t)*unit) for x,y,t in self.vertices],[],self.faces)
        mesh.uv_layers.new().data.foreach_set("uv",np.array(self.uv,np.float32))
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
        assert all(e.is_manifold for e in bm.edges)
        bm.to_mesh(mesh)
        bm.free()
        mesh.update()
        assert not mesh.validate()
        obj = bpy.data.objects.new(name+"_Geo",mesh)
        bpy.context.scene.collection.objects.link(obj)
        obj.parent = rig
        mesh.materials.append(mat)
        obj.vertex_groups.new(name=name).add(range(len(mesh.vertices)),1,"REPLACE")
        obj.modifiers.new("R15","ARMATURE").object = rig
        obj["joint"] = layout[name][1]

def project(color, limit, start, end, side=None):
    def uv(x,y,t,i):
        if i < 0: return color
        t = max(start,min(end,t))
        if i in (2,3,4,10,11,12):
            x = max(-limit,min(limit,x))
            return (213+x,t) if i<6 else (884-x,t)
        if side: return side(x,y,t)
        return color
    return uv

def head(p):
    # Cráneo de sección cuadrada redondeada, con frente plana para la mirada.
    rings = []
    for t,w,d in [(31,21,23),(36,33,36),(47,44,44),(60,49,48),(74,50,49),(122,50,49),(131,47,46),(138,39,41)]:
        ring = []
        for i in range(48):
            a = i*pi/24
            def power(x): return np.sign(x)*abs(x)**.49
            ring.append((w*power(sin(a)), -d*power(cos(a)), t))
        rings.append(ring)
    def face(x,y,t,i):
        if i<0: return "skin"
        if min(i,47-i)<8 or 16<=i<32:
            limit = min(42, 20+(t-31)*.95) if t<60 else 44
            u = max(-limit,min(limit,x))
            return (884-u if 16<=i<32 else 213+u, min(131,max(52,t)))
        return "skin"
    p.loft(rings,face)
    # Mechones de la cresta: sección romboidal en torno al perfil sagital.
    def lock(path, shift=0):
        p.loft([[(shift-w,y,t),(shift-w*.51,y-dy*.74,t-dt*.74),(shift,y-dy,t-dt),
                 (shift+w*.62,y-dy*.72,t-dt*.72),(shift+w,y,t),(shift,y+dy,t+dt)]
                for y,t,w,dy,dt in path],
               lambda x,y,t,i: ["dark","light","hair","dark","ink","dark"][i] if i>=0 else "dark")
    lock([(-47,51,10,6,3),(-40,34,14,7,8),(-23,24,15,3,10),(0,22,14,0,10),
          (22,27,14,-3,10),(40,39,13,-7,8),(50,59,12,-8,4),(51,87,9,-6,1),(49,121,.6,-1,0)])
    for s in [-1,1]:
        lock([(-38,32,5,4,5),(-49,46,7,5,3),(-52,60,6,4,1),(-52,76,.45,1,0)],s*9)
        lock([(0,27,5,0,6),(29,33,9,-5,9),(47,49,7,-7,4),(54,74,.5,-1,0)],s*7)
    lock([(-35,35,10,6,5),(-49,45,11,9,4),(-54,62,9,8,2),(-55,77,5,5,1),(-53,94,.45,1,0)])
    lock([(-22,25,8,1,5),(4,19,11,0,7),(25,19,8,-2,7),(43,27,.5,0,1)])

def body(parts):
    head(parts["Head"])
    chest, waist = parts["UpperTorso"], parts["LowerTorso"]
    chest.box(0,0,144,132,81,115,project("skin",57,157,257),12,6)
    waist.box(0,0,253,131,80,39,project("skin",58,254,285),11,4)
    waist.box(0,0,284,152,82,22,"shade",8,5)
    for s in (-1,1):
        for y in (-40,40):
            for part,t,h in [(chest,174,83),(waist,255,40)]:
                part.box(34*s,y,t,12,8,h,"ink",2,1)
                part.box(34*s,y*1.05,t+1,8,6,h-2,"pants",1,1)
            for part,t,r in [(chest,181,4),(waist,290,6)]:
                if y<0: part.stud(s*34,-46,t,r)
                else: part.stud(s*34,46,t,r)
    for t,h,w,d,c in [(185,27,136,93,"ink"),(188,21,138,95,"pants")]:
        chest.box(0,0,t,w,d,h,c,11,1)
    for t,h,w,d,c in [(132,22,106,102,"ink"),(135,16,108,104,"white"),
                      (141,5,109,105,"ink"),(142,2,110,106,"wine")]:
        chest.box(0,0,t,w,d,h,c,27,.6)
    for s in (-1,1):
        for dep,a,c in [(-54,9,"ink"),(-56,7,"red")]:
            chest.loft([[(x*s,dep+v,147+z*r) for v,z in [(-4,-1),(4,-1),(4,1),(-4,1)]]
                        for x,r in [(3,a*.55),(16,a),(18,a*.8)]],c)
    chest.box(0,-60,140,13,9,14,"wine",3,2)
    chest.box(0,-62,142,10,8,9,"red",2,1)
    for s,side in sides:
        def arm(x,y,t):
            return (551-y*.90,max(159,min(t,264)))
        for part,t,h in [("UpperArm",147,85),("LowerArm",226,59),("Hand",281,33)]:
            p = parts[side+part]
            p.box(s*96,-4,t,68,76,h,"skin" if part=="Hand" else project("skin",124,max(157,t),min(267,t+h),arm),9,5)
        cuff = parts[side+"Hand"]
        for t,h,w,d,c in [(269,29,73,81,"ink"),(272,23,74,82,"white"),(291,3,74.5,83,"grey")]:
            cuff.box(s*96,-4,t,w,d,h,c,7,1)
        cuff.stud(s*120,-46,285,4.7)
        cuff.stud(s*120,38,285,4.7)
        for part,t,h in [("UpperLeg",294,68),("LowerLeg",356,64),("Foot",415,29)]:
            foot = part=="Foot"
            c = "skin" if foot else "pants"
            def flank(x,y,t):
                return (562-max(-40,min(40,y)),t)
            p = parts[side+part]
            p.box(s*39.5,-4 if foot else 0,t,76,91 if foot else 82,h,
                  project(c,71,max(421 if foot else 317,t),min(437 if foot else 413,t+h),flank),7,4)

def build():
    assert bpy.app.background
    out.mkdir(exist_ok=True,parents=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rig = armature("Eso",layout,base)
    mat = material()
    parts = {name:Piece() for name in layout}
    body(parts)
    for name,p in parts.items(): p.finish(name,rig,mat)
    configure()
    for area in bpy.context.screen.areas:
        if area.type=="VIEW_3D": area.spaces.active.region_3d.view_location=(0,0,1.45)
    bpy.context.view_layer.update()
    bpy.ops.wm.save_as_mainfile(filepath=str(out/"EsoR15.blend"),compress=True)
    bpy.ops.export_scene.fbx(filepath=str(out/"EsoR15.fbx"),axis_forward="-Z",axis_up="Y",
        apply_scale_options="FBX_SCALE_UNITS",add_leaf_bones=False,bake_anim=False,
        path_mode="COPY",embed_textures=True,use_triangles=True,use_mesh_modifiers=False)
    bpy.ops.export_scene.gltf(filepath=str(out/"EsoR15.glb"),export_format="GLB",export_animations=False)
    # La técnica se hornea en la misma base local que los ciclos de locomoción.
    from miniboss_base_motion import ClipSpec, build_sampler
    from mathutils import Quaternion, Euler
    attack = "WingKing"
    library.CLIP_MAP[attack] = ClipSpec(attack, "State", "Action", 33, False,
        ((8,"Spread"),(13,"Release"),(22,"Impact")), "Alas de sangre y descarga convergente.", 12)
    library.PRESETS["eso"] = (library.PRESETS["heavy_13"][0]+[attack], "beast_brawler")
    def sampler(profile):
        normal = build_sampler(profile)
        def sample(clip,frame):
            if clip != attack: return normal(clip,frame)
            def ramp(a,b):
                t = max(0,min(1,(frame-a)/(b-a)))
                return t*t*(3-2*t)
            spread = ramp(0,10)*(1-ramp(10,18))
            strike = ramp(11,18)*(1-ramp(21,33))
            q = {name:Quaternion() for name in layout}
            q["UpperTorso"] = Euler((.13*spread-.23*strike,0,.1*spread)).to_quaternion()
            q["Head"] = Euler((-.18*spread+.13*strike,0,-.1*spread)).to_quaternion()
            for sign,side in sides:
                q[side+"UpperArm"] = Euler((.23*spread-1.63*strike,-sign*(1.23*spread+.15*strike),0)).to_quaternion()
                q[side+"LowerArm"] = Euler((-.43*spread-.24*strike,0,0)).to_quaternion()
            return q,Vector((0,0,0))
        return sample
    def adapt(rot,pos,names,rig_height):
        if "UpperTorso" in rot: return rot,pos,"LowerTorso"
        return retarget(rot,pos,names,rig_height)
    library.build_sampler = sampler
    library.map_pose_to_rig = adapt
    sys.argv = [sys.argv[0],"--","--blend",str(out/"EsoR15.blend"),"--out-dir",str(out/"Motion"),
                "--preset","eso","--foot-meshes","LeftFoot_Geo","RightFoot_Geo",
                "--export-fbx","--save-name","EsoR15Motion","--fbx-scale","FBX_SCALE_UNITS"]
    library.main()

if __name__=="__main__":
    build()
