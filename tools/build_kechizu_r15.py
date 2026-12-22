"""Kechizu R15. Secciones medidas en la ficha, frente hacia -Y, origen en la cadera."""
import sys
from pathlib import Path
from math import sin, cos, pi, copysign
from mathutils import Vector, Quaternion, Euler
import bpy, bmesh
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from r6_body import ROOT, configure
from build_kabuto_r15 import armature, retarget
import apply_motion_to_character as library

out = ROOT / "art/Bosses/Kechizu/R15"
unit = 9/316
sides = [(1,"Left"),(-1,"Right")]
layout = {}

def point(x,y,t):
    return (x*unit,y*unit,(245-t)*unit)

def joint(name,parent,motor,x,y,t,end):
    layout[name] = (parent,motor,point(x,y,t),point(x,y,end))

joint("LowerTorso","HumanoidRootNode","Root",0,0,245,201)
joint("UpperTorso","LowerTorso","Waist",0,5,201,125)
joint("Head","UpperTorso","Neck",0,-18,134,39)
for s,side in sides:
    joint(side+"UpperArm","UpperTorso",side+"Shoulder",s*85,0,150,204)
    joint(side+"LowerArm",side+"UpperArm",side+"Elbow",s*99,2,204,255)
    joint(side+"Hand",side+"LowerArm",side+"Wrist",s*100,-12,255,292)
    joint(side+"UpperLeg","LowerTorso",side+"Hip",s*29,0,245,293)
    joint(side+"LowerLeg",side+"UpperLeg",side+"Knee",s*34,-2,293,327)
    joint(side+"Foot",side+"LowerLeg",side+"Ankle",s*35,0,327,346)

colors = dict(teal="529596", shade="386874", deep="234751", light="72b1b1", ink="10151a",
              tooth="ece2c6", horn="c1b8a1", gum="361f2b", claw="7e8481", black="080a0c")

def material():
    # El atlas conserva los píxeles de las vistas sin volver a pintar los detalles de la ficha.
    src = bpy.data.images.load(str(out.parent/"Reference.png"))
    assert tuple(src.size)==(1344,756)
    buf = np.empty(1344*756*4,np.float32)
    src.pixels.foreach_get(buf)
    atlas = np.ones((1024,1024,4),np.float32)
    atlas[:756,:930] = buf.reshape(756,1344,4)[::-1,:930]
    for i,c in enumerate(colors.values()):
        atlas[800:864,i*64:i*64+64,:3] = np.array(list(bytes.fromhex(c)))/255
    img = bpy.data.images.new("KechizuAtlas",1024,1024,alpha=False)
    img.pixels.foreach_set(atlas[::-1].copy().ravel())
    img.filepath_raw = str(out/"KechizuAtlas.png")
    img.file_format = "PNG"
    img.save()
    img.pack()
    bpy.data.images.remove(src)
    mat = bpy.data.materials.new("Kechizu")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    shader = next(n for n in nodes if n.type=="BSDF_PRINCIPLED")
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.location = (-460,210)
    nodes.active = tex
    mat.node_tree.links.new(tex.outputs["Color"],shader.inputs["Base Color"])
    shader.inputs["Roughness"].default_value = .9
    shader.inputs["Specular IOR Level"].default_value = .18
    return mat

def power(a,k):
    return copysign(abs(a)**k,a)

class Piece:
    def __init__(self):
        self.vertices,self.faces,self.uv = [],[],[]

    def loft(self,rows,paint,n=24,k=.85,cap="shade"):
        offset = len(self.vertices)
        for t,x,y,w,d in rows:
            for i in range(n):
                a = 2*pi*i/n
                self.vertices.append((x+w*power(sin(a),k),y-d*power(cos(a),k),t))
        def face(ids,seg):
            self.faces.append([offset+i for i in ids])
            for i in ids:
                x,y,t = self.vertices[offset+i]
                if seg<0:
                    uv = cap
                elif callable(paint):
                    uv = paint(x,y,t,cos((seg+.5)*2*pi/n),rows[i//n])
                else:
                    uv = paint
                u,v = (32+64*list(colors).index(uv),832) if isinstance(uv,str) else uv
                self.uv.extend((u/1024,1-v/1024))
        for j in range(len(rows)-1):
            for i in range(n):
                a,b = j*n+i,j*n+(i+1)%n
                face([a,b,b+n,a+n],i)
        face(range(n),-1)
        face(range(n*(len(rows)-1),n*len(rows)),-2)

    def finish(self,name,rig,mat):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([point(*v) for v in self.vertices],[],self.faces)
        mesh.uv_layers.new().data.foreach_set("uv",np.array(self.uv,np.float32))
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
        assert all(e.is_manifold for e in bm.edges)
        for f in bm.faces: f.smooth = len(f.verts)==4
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

def body(parts):
    head,upper,lower = [parts[n] for n in ("Head","UpperTorso","LowerTorso")]
    def face(x,y,t,c,row):
        if abs(c)<.46:
            return (min(509,477-y*.90),min(125,max(48,t)))
        if c<0:
            return (769-.91*x,min(80,t+4))
        return (182.5+.985*x,max(40+.009*x*x,min(t,151-.004*x*x)))
    head.loft([(t,0,y,w,d) for t,y,w,d in [
        (35,-23,8,13),(37,-23,21,26),(41,-22,32,35),(47,-22,38,40),
        (58,-22,41,43),(76,-23,42,45),(85,-24,42,46),(97,-24,42,45),
        (109,-25,42,42),(118,-28,36,38),(140,-36,34,29),(146,-43,30,21),
        (152,-47,21,15),(155,-49,10,9)]],face,40,.66)
    # Relieve de las dos órbitas y su borde lagrimal.
    for s,_ in sides:
        head.loft([(94+11*a,20*s,-66,11*b,4*b) for a,b in
                   [(-1,.2),(-.78,.67),(-.36,.94),(0,1),(.55,.85),(.9,.5),(1,.16)]],
                  lambda x,y,t,c,r:(182.5+x,t) if c>0 else "black",16,1,"black")
    def trunk(x,y,t,c,row):
        if c<0: return (769-x*.96,max(91+.0063*x*x,min(t,244)))
        if c<.32: return (769-.92*x,max(100+.005*x*x,min(t,244)))
        if t<201 and row[3] in (39,50) and t>=180:
            return (182.5+x,202)
        return (182.5+x,min(245,max(t,113+.003*x*x)))
    upper.loft([(t,0,y,w,d) for t,y,w,d in [
        (86,0,22,27),(93,0,40,37),(102,0,54,42),(112,0,67,46),(122,-1,78,49),
        (139,-2,77,51),(154,-2,70,53),(173,-1,64,51),(188,0,60,48),
        (198,0,55,46),(201,0,54,45)]],trunk,40,.64,"gum")
    lower.loft([(t,0,y,w,d) for t,y,w,d in [
        (180,0,39,35),(193,0,50,40),(201,0,54,45),(210,-1,53,44),
        (227,0,51,41),(240,0,53,41),(246,0,52,40),(249,0,45,35)]],trunk,40,.64)
    lower.loft([(179,0,-28,25,10),(190,0,-29,33,13),(206,0,-29,36,13)],"gum",32,.7,"gum")
    # Incisivos de la boca abdominal con coronas individuales y color proyectado.
    for s,_ in sides:
        for part,teeth in [(upper,[(8,189,7.6,9.4),(21,187,5.8,9),(31,183,4.7,8),(40,178,4,7)]),
                           (lower,[(6.5,218,6,7.4),(19,214,5.1,8.2),(29,209,4,7)])]:
            for x,t,w,h in teeth:
                y = (-48 if part==upper else -44)+10*(x/40)**3
                part.loft([(t+h*a,s*(x+a*1.1),y,w*b,4*b) for a,b in
                    [(-1,.42),(-.8,.8),(-.48,1),(.45,1),(.85,.78),(1,.44)]],
                    lambda x,y,t,c,r:(182.5+x,t) if c>.15 else "horn",12,.8,"horn")
    # Apófisis dorsales en disminución, visibles de perfil.
    for t,y,w in [(98,40,7),(117,46,7),(137,47,7),(157,47,6),(178,46,5.5),(197,42,5),(216,40,4),(231,39,3)]:
        (upper if t<201 else lower).loft([(t+a*w,0,y+b*w,r*w,r*w) for a,b,r in
            [(-1.6,.4,.14),(-.45,.65,.8),(.55,.5,1),(.95,.1,.66),(1.22,0,.3)]],
            lambda x,y,t,c,r:(769-x,t) if c<0 else "shade",10,.82)
    for s,side in sides:
        def limb(key,rows,arm):
            def paint(x,y,t,c,row):
                _,cx,cy,w,d = row
                f = (x-cx)/w*s
                if abs(c)<.49:
                    if key=="Hand": return (min(499,462-y*.75),min(276,max(t,255)))
                    return (min(491,457-y*.85),max(129,min(t,263))) if arm else (min(478,465-y*.75),min(339,max(t,250)))
                if arm:
                    start = np.interp(t,[117,134,151,175,194,207,223,245,256,274,282],
                                         [75,72,69,69,78,78,75,86,84,94,96])
                    end = np.interp(t,[117,134,151,175,194,207,223,245,256,274,282],
                                       [84,103,109,113,112,119,121,118,118,120,118])
                else:
                    start = np.interp(t,[244,267,290,304,324,343],[3,9,16,11,13,14])
                    end = np.interp(t,[244,267,290,304,324,343],[49,55,55,58,56,63])
                u = (start+end)/2+f*(end-start)*.49
                v = min(341 if c>0 else 340,max(121 if arm else 250,t))
                return (182.5+s*u,v) if c>0 else (769-s*u,v)
            parts[side+key].loft([(t,s*x,y,w,d) for t,x,y,w,d in rows],paint,24,.91)
        limb("UpperArm",[(117,81,2,7,10),(121,83,1,15,20),(131,87,0,20,27),(146,90,0,22,30),
             (162,91,0,20,26),(175,92,0,23,27),(191,95,1,21,24),(203,99,2,18,19),(212,99,2,12,14)],True)
        limb("LowerArm",[(191,98,1,13,17),(203,99,2,19,22),(216,100,1,22,24),(228,101,-2,20,22),
              (241,102,-8,16,18),(254,101,-13,17,17),(260,101,-15,14,15)],True)
        limb("Hand",[(246,101,-10,14,14),(255,100,-14,18,18),(266,100,-19,20,22),
              (277,102,-23,19,21),(283,105,-26,14,17)],True)
        palm = parts[side+"Hand"]
        for j in range(3):
            x,y = 93+11*j,-40+14*j
            z = 299-j*3
            def finger(x,y,t,c,r):
                return (182.5+s*(101+(x-r[1])*s),min(289,t)) if c>.25 else "shade"
            palm.loft([(t,s*(x+dx),y+dy,w,d) for t,dx,dy,w,d in
                       [(270,0,4,5,7),(280,1,0,6.4,8),(z-8,0,-1,6.1,7),(z,-4,0,5.3,6),(z+4,-8,2,4,4)]],finger,12)
            palm.loft([(t,s*(x+dx),y+dy,w,w) for t,dx,dy,w in
                       [(z,-5,0,4),(z+5,-8,2,4.2),(z+9,-13,4,2.7),(z+11,-19,7,.4)]],
                       lambda x,y,t,c,r:"claw" if c>.45 else "ink",10,1,"ink")
        palm.loft([(t,s*x,y,w,w) for t,x,y,w in [(254,88,-22,6),(264,81,-26,9),(272,75,-29,7),(281,74,-31,5)]],
                  lambda x,y,t,c,r:"teal" if c>.2 else "shade",12)
        palm.loft([(t,s*x,-31,w,w) for t,x,w in [(278,74,4),(283,74,3),(290,77,.4)]],"ink",10)
        limb("UpperLeg",[(237,26,0,20,21),(246,27,0,25,27),(262,30,-1,27,30),
              (276,33,-2,26,27),(291,34,-2,21,22),(299,34,-2,15,17)],False)
        limb("LowerLeg",[(283,35,0,16,20),(294,34,-2,22,24),(305,35,0,24,25),
              (318,35,1,22,24),(329,35,0,21,23),(334,35,-1,17,18)],False)
        limb("Foot",[(317,35,0,19,22),(326,36,-3,22,26),(334,37,-10,26,34),
             (341,37,-12,28,37),(347,37,-12,26,36)],False)
        for j in range(4):
            x = 22+j*12
            y = -48+abs(j-1.5)*3
            foot = parts[side+"Foot"]
            foot.loft([(t,s*(x+dx),y+dy,w,d) for t,dx,dy,w,d in
                      [(334,0,9,4,6),(338,0,5,7.5,11),(345,1,3,7.2,10),(348,2,3,6,8)]],
                      lambda x,y,t,c,r:"teal" if c>.2 else "shade",12)
            foot.loft([(t,s*(x+dx),y+dy,w,d) for t,dx,dy,w,d in
                       [(338,0,-3,3,4),(342,1,-7,5,6),(346,3,-11,3.5,4),(351-abs(j-1.5),6,-15,.4,.5)]],
                       lambda x,y,t,c,r:"horn" if c>.8 else ("claw" if c>.24 else "ink"),12,1,"ink")

def build():
    assert bpy.app.background
    out.mkdir(exist_ok=True,parents=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rig = armature("Kechizu",layout,Vector((0,0,0)))
    mat = material()
    parts = {name:Piece() for name in layout}
    body(parts)
    for name,p in parts.items(): p.finish(name,rig,mat)
    configure()
    for area in bpy.context.screen.areas:
        if area.type=="VIEW_3D": area.spaces.active.region_3d.view_location=(0,0,1.5)
    bpy.context.view_layer.update()
    bpy.ops.wm.save_as_mainfile(filepath=str(out/"KechizuR15.blend"),compress=True)
    bpy.ops.export_scene.fbx(filepath=str(out/"KechizuR15.fbx"),axis_forward="-Z",axis_up="Y",
        apply_scale_options="FBX_SCALE_UNITS",add_leaf_bones=False,bake_anim=False,
        path_mode="COPY",embed_textures=True,use_triangles=True,use_mesh_modifiers=False)
    bpy.ops.export_scene.gltf(filepath=str(out/"KechizuR15.glb"),export_format="GLB",export_animations=False)
    motion()

def motion():
    from miniboss_base_motion import ClipSpec, build_sampler
    attacks = ["RotBite","RakingClaw"]
    for name,description in zip(attacks,["Mordida de la boca abdominal.","Zarpazo cruzado de tres filos."]):
        library.CLIP_MAP[name] = ClipSpec(name,"Attack","Action",32,False,
            ((10,"Windup"),(18,"Impact")),description,17)
    library.PRESETS["kechizu"] = (library.PRESETS["heavy_13"][0]+attacks,"beast_brawler")
    def sampler(profile):
        normal = build_sampler(profile)
        def sample(clip,f):
            if clip not in attacks: return normal(clip,f)
            def ramp(a,b):
                t = max(0,min(1,(f-a)/(b-a)))
                return t*t*(3-2*t)
            wind = ramp(0,10)*(1-ramp(11,17))
            hit = ramp(11,17)*(1-ramp(19,32))
            brace = ramp(0,10)*(1-ramp(14,30))
            q = {name:Quaternion() for name in layout}
            def pose(name,x=0,y=0,z=0):
                q[name] = Euler((x,y,z)).to_quaternion()
            bend = -.11*wind+.37*hit
            pose("LowerTorso",bend)
            for s,side in sides:
                pose(side+"UpperLeg",-.33*brace-bend,-s*.1*brace)
                pose(side+"LowerLeg",.63*brace)
                pose(side+"Foot",-.30*brace)
            if clip==attacks[0]:
                pose("UpperTorso",-.31*wind+.12*hit)
                pose("Head",.28*wind-.29*hit)
                for s,side in sides:
                    pose(side+"UpperArm",.51*wind-1.02*hit,-s*(.73*wind+.27*hit))
                    pose(side+"LowerArm",-.54*brace)
                    pose(side+"Hand",-.4*hit,s*.15*hit)
            else:
                pose("UpperTorso",.07*brace,.09*wind,-.56*wind+.68*hit)
                pose("Head",-.23*hit,0,.51*wind-.57*hit)
                pose("RightUpperArm",-.67*wind-1.34*hit,1.05*wind,.31*hit)
                pose("RightLowerArm",-.53*wind-.13*hit,0,.45*hit)
                pose("RightHand",.23*wind-.39*hit)
                pose("LeftUpperArm",-.88*wind+.69*hit,-.36*brace)
                pose("LeftLowerArm",-.47*brace)
            return q,Vector((0,-.54*hit,0))
        return sample
    def adapt(rot,pos,names,rig_height):
        if "UpperTorso" in rot: return rot,pos,"LowerTorso"
        return retarget(rot,pos,names,rig_height)
    library.build_sampler = sampler
    library.map_pose_to_rig = adapt
    sys.argv = [sys.argv[0],"--","--blend",str(out/"KechizuR15.blend"),"--out-dir",str(out/"Motion"),
                "--preset","kechizu","--foot-meshes","LeftFoot_Geo","RightFoot_Geo",
                "--export-fbx","--save-name","KechizuR15Motion","--fbx-scale","FBX_SCALE_UNITS"]
    library.main()

if __name__=="__main__":
    build()
