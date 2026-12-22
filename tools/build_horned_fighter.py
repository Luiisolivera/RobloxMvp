"""Reconstrucción de la ficha y el volumen de la vista previa de Tripo. Escala en píxeles de la ficha."""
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

out = ROOT / "art/Bosses/HornedFighter/R15"
unit = 9/332
sides = [(1,"Left"),(-1,"Right")]
layout = {}

def point(x,y,t):
    return (x*unit,y*unit,(240-t)*unit)

def joint(name,parent,motor,x,y,t,end):
    layout[name] = (parent,motor,point(x,y,t),point(x,y,end))

joint("LowerTorso","HumanoidRootNode","Root",0,0,240,211)
joint("UpperTorso","LowerTorso","Waist",0,0,211,119)
joint("Head","UpperTorso","Neck",0,-3,121,42)
for s,side in sides:
    joint(side+"UpperArm","UpperTorso",side+"Shoulder",s*76,0,144,192)
    joint(side+"LowerArm",side+"UpperArm",side+"Elbow",s*85,0,192,236)
    joint(side+"Hand",side+"LowerArm",side+"Wrist",s*86,-5,236,269)
    joint(side+"UpperLeg","LowerTorso",side+"Hip",s*27,0,240,287)
    joint(side+"LowerLeg",side+"UpperLeg",side+"Knee",s*32,-2,287,331)
    joint(side+"Foot",side+"LowerLeg",side+"Ankle",s*33,0,331,351)

colors=dict(bone="E8DBC4",shade="C8B69E",ink="2C2524",cloth="E9E9ED",fold="B5B7C0",
            bark="5F4F3C",oak="8C7657",wood="423627",claw="3C3033",dark="201B20",
            pants="2A2C36",hem="1B1C22",light="F4EBD6",tooth="F7F4E7")

def material():
    # El atlas conserva los píxeles de las vistas sin volver a pintar los detalles de la ficha.
    src = bpy.data.images.load(str(out.parent/"References/Reference.png"))
    assert tuple(src.size)==(1344,756)
    buf = np.empty(1344*756*4,np.float32)
    src.pixels.foreach_get(buf)
    atlas = np.ones((1024,1024,4),np.float32)
    sheet = buf.reshape(756,1344,4)[::-1]
    for x0,x1,y0,y1 in [(70,298,18,358),(430,545,18,358),(650,881,18,358),(120,229,397,715)]:
        atlas[y0:y1,x0:x1]=sheet[y0:y1,x0:x1]
    for i,c in enumerate(colors.values()):
        atlas[800:864,i*64:i*64+64,:3] = np.array(list(bytes.fromhex(c)))/255
    img = bpy.data.images.new("HornedFighterAtlas",1024,1024,alpha=False)
    img.pixels.foreach_set(atlas[::-1].copy().ravel())
    img.filepath_raw = str(out/"HornedFighterAtlas.png")
    img.file_format = "PNG"
    img.save()
    img.pack()
    bpy.data.images.remove(src)
    mat = bpy.data.materials.new("HornedFighter")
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

    def loft(self,rows,paint,n=24,k=.85,cap="bone",warp=None):
        offset = len(self.vertices)
        for t,x,y,w,d in rows:
            for i in range(n):
                a = 2*pi*i/n
                v=(x+w*power(sin(a),k),y-d*power(cos(a),k),t)
                self.vertices.append(warp(*v) if warp else v)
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


def clamp(x,a,b):
    return max(a,min(b,x))

def skull(head):
    def face(x,y,t,c,row):
        if -.43<c<.81:
            return (clamp(477-y*.86,440,501),clamp(t,45+.005*y*y,115))
        if c<0: return (768.5-.95*x,clamp(t,43+.009*x*x,118-.003*x*x))
        return (182+x*.98,clamp(t,42+.009*x*x,125-.009*x*x))
    head.loft([(t,0,y,w,d) for t,y,w,d in [
        (40.5,0,5,7),(42,0,15,19),(46,0,24,26),(51,0,30,33),
        (62,0,35,38),(75,0,37,40),(84,-1,38,40),(91,-1,37,40),
        (95,-2,35,37),(99,-3,34,36),(104,-5,34,37),(110,-6,32,37),
        (115,-7,31,35),(119,-9,24,32),(124,-12,18,28),(126,-14,10,21)]],face,40,.82)
    # Relieve mandibular, sonrisa y extremos de las placas laterales.
    head.loft([(t,0,y,w,d) for t,y,w,d in [
        (96,-37,17,3),(99,-39,22,5),(103,-40,21,6),(109,-40,19,6),
        (114,-40,15,5),(116,-39,10,4)]],lambda x,y,t,c,r:(182+x,t),32,.78)
    for s,_ in sides:
        head.loft([(t,s*x,y,w,d) for t,x,y,w,d in [
            (81,34,-4,2,5),(87,35,-5,4,12),(94,33,-7,4,13),
            (99,30,-16,4,9),(108,28,-21,5,8),(115,25,-26,4,8),(121,17,-30,3,4)]],face,14)
        # Las ramas brotan de la órbita y se curvan hacia delante antes de bifurcarse.
        def bark(x,y,t,c,row):
            f=(x-row[1])/row[3]*s
            if c<-.32: return "wood"
            if c<.28: return "bark"
            u=np.interp(t,[23,36,50,62,75,81,87,91],[31,29,29,28,27,24,21,17])
            w=np.interp(t,[23,36,50,62,75,81,87,91],[.4,1.7,3.5,4.1,5,6.4,5,1.8])
            return (182+s*(u+f*w),clamp(t,28,89))
        for rows in [
            [(22,31,-51,.4),(29,29,-52,1.9),(39,29,-53,2.3),(47,29,-54,4),
             (53,28,-54,4.5),(65,28,-54,5.1),(73,27,-52,6.3),(78,25,-49,8),
             (82,23,-45,9),(86,21,-40,8),(91,18,-35,5),(94,16,-33,2)],
            [(35,35,-51,.35),(42,34,-53,2),(47,32,-54,2.6),(54,28,-54,2.1)],
            [(33,21,-55,.35),(39,22,-56,1.7),(45,25,-55,2.6),(49,28,-54,2.4)]]:
            head.loft([(t,s*x,y,w,w*1.18) for t,x,y,w in rows],
                bark if len(rows)>5 else lambda x,y,t,c,r:"oak" if c>.5 else "wood",12,1,"wood")

def trunk(upper,lower):
    def skin(x,y,t,c,r):
        if c<0: return (768-.96*x,clamp(t,121+.001*x*x,223))
        return (182+.985*x,clamp(t,120+.0018*x*x,224))
    upper.loft([(t,0,y,w,d) for t,y,w,d in [
        (111,0,23,23),(117,0,31,27),(122,0,52,32),(128,0,58,36),(140,0,59,39),
        (152,0,59,40),(163,0,58,39),(174,0,55,35),(185,0,53,32),(198,0,50,31),
        (208,0,49,30),(216,0,48,29)]],skin,40,.61)
    for s,_ in sides:
        upper.loft([(t,25*s,y,w,d) for t,y,w,d in [
            (126,-30,13,4),(132,-31,23,7),(144,-32,27,10),(157,-32,26,10),
            (168,-31,22,8),(175,-30,14,4)]],skin,20)
    lower.loft([(t,0,0,w,d) for t,w,d in [(200,47,28),(211,49,30),(220,50,30),(231,51,32)]],skin,32,.63)
    lower.loft([(t,0,0,w,d) for t,w,d in [(229,49,31),(239,53,35),(255,54,34),(265,39,27),(270,13,17)]],
               lambda x,y,t,c,r:(768-x,clamp(t,241,265)),32,.63,"pants")
    # Las secciones del manto cambian de inclinación a medida que suben por el hombro.
    def sash(x,y,t,c,r):
        return (182+x,clamp(t,115,199)) if c>=0 else (768-x,clamp(t,116,199))
    def drape(x,y,i):
        u=(x+58)/116
        top=183-14*u-64*u*u
        bottom=200-11*u
        return x,y*(1+.027*sin(i*1.8+u*3)),top+(bottom-top)*i/10
    upper.loft([(i,1,0,w,d) for i,w,d in [
        (0,52,36),(1,56,40),(2,58,42),(3,59,43),(4,59,43),
        (5,59,45),(6,58,44),(7,58,45),(8,57,44),(9,54,42),(10,52,39)]],sash,48,.55,"cloth",drape)
    # Cinturón, nudo central y dos cabos independientes.
    lower.loft([(t,0,0,w,d) for t,w,d in [(221,50,31),(224,54,34),(230,53,35),(236,54,35),(240,53,34)]],
               lambda x,y,t,c,r:(182+.96*x if c>=0 else 768-.96*x,clamp(t,223,239)),32,.59,"fold")
    for s,_ in sides:
        lower.loft([(t,s*x,y,w,d) for t,x,y,w,d in [
            (229,6,-35,4,2),(237,10,-37,6,3),(249,14,-39,8,3),(259,17,-39,9,3),
            (268,18,-40,9,3),(274,15,-41,4,2),(277,12,-41,1,1)]],
            lambda x,y,t,c,r:(182+x,t) if c>.2 else "fold",12,.6,"fold")
    lower.loft([(t,0,-39,w,d) for t,w,d in [(225,5,4),(227,9,6),(233,9,7),(240,7,6),(242,4,4)]],
               lambda x,y,t,c,r:(182+x,t),16,.58,"fold")


def limbs(parts):
    for s,side in sides:
        def limb(key,rows):
            def paint(x,y,t,c,r):
                arm=key.endswith("Arm") or key=="Hand"
                if abs(c)<.38:
                    if arm:
                        if s>0: return (clamp(182+y*.76,152,206),clamp(t+376,505,616))
                        return (clamp(465-y*.8,444,487),clamp(t,129,247))
                    if key=="Foot": return (clamp(471-y*.94,450,504),clamp(t,333,347))
                    return (clamp(473-y*.86,445,499),clamp(t,245,331))
                if arm:
                    u=abs(x)
                    if s>0 and t<185 and c>0: u=clamp(u,43,105)
                    elif s>0: u=clamp(u,60,105)
                    else: u=clamp(u,57,104)
                    if c<0: return (768-s*u,clamp(t,126 if s<0 else 120,250))
                    return (182+s*u,clamp(t,126 if s<0 else 115+.008*(u-61)**2,250))
                if key=="Foot":
                    return (182+s*clamp(abs(x),11,55),clamp(t,331,345)) if c>0 else (768-s*clamp(abs(x),11,54),clamp(t,334,348))
                u=clamp(abs(x),3 if t>266 else 0,63)
                if c>0 and t<277:
                    # Evitar que el lazo se imprima también en el pantalón.
                    u=max(u,30)
                return (182+s*u if c>0 else 768-s*u,clamp(t,241,330))
            color="pants" if "Leg" in key else ("cloth" if s>0 and key.endswith("Arm") else "shade")
            parts[side+key].loft([(t,x*s,y,w,d) for t,x,y,w,d in rows],paint,28,.67,color)
        if s<0:
            limb("UpperArm",[(123,75,1,13,15),(125,78,0,20,22),(131,78,0,23,27),
                (144,79,0,23,29),(155,79,0,22,27),(166,79,-1,21,26),
                (177,82,-2,22,26),(188,84,0,20,22),(198,85,0,16,18)])
            limb("LowerArm",[(184,84,0,16,17),(191,85,0,21,22),(203,86,-1,22,25),
                (215,87,-1,20,23),(228,87,-3,18,21),(240,87,-5,19,20)])
        else:
            limb("UpperArm",[(112,56,0,6,11),(115,65,0,15,23),(119,71,0,21,31),
                (125,75,0,25,36),(137,76,0,29,39),(149,77,0,30,40),(158,79,0,29,40),
                (169,80,0,30,38),(179,81,0,25,34),(186,81,0,23,28),(195,82,0,20,22)])
            limb("LowerArm",[(183,82,0,19,21),(191,82,0,23,24),(201,84,-1,24,26),
                (214,85,-2,24,26),(225,86,-4,23,24),(237,86,-5,22,24),(244,87,-6,20,22)])
        limb("Hand",[(229,86,-4,15,17),(238,87,-6,19,21),(247,87,-8,20,21),(253,88,-9,17,18)])
        hand=parts[side+"Hand"]
        def nail(x,y,t,c,r):
            if c<-.2: return "dark"
            return "claw" if c>.48 else "ink"
        for j in range(3):
            x=81+9*j
            y=-22+12*j
            hand.loft([(t,s*(x+dx),y+dy,w,w*1.38) for t,dx,dy,w in [
                (246,0,0,3.5),(251,1,-1,5.9),(262,1,-2,5.6),(269,-3,-3,4.2),
                (274,-8,-4,2.8),(278,-13,-5,.36)]],nail,12,.77,"dark")
        hand.loft([(t,s*x,-19,w,w*1.28) for t,x,w in [(235,73,4),(242,70,7),(249,68,6),
            (256,67,4),(264,70,.45)]],nail,12,.82,"dark")
        limb("UpperLeg",[(233,26,0,23,29),(241,27,0,27,34),(253,28,0,28,36),
            (267,29,0,29,37),(279,31,-2,29,36),(288,32,-2,28,35),(295,33,-1,25,32)])
        limb("LowerLeg",[(278,31,-1,25,32),(286,32,-2,29,35),(298,33,-1,31,37),
            (307,34,0,32,38),(314,34,0,29,35),(322,33,0,24,30),(325,33,0,24,31),
            (331,33,0,24,30),(333,33,0,21,27)])
        limb("Foot",[(325,33,0,21,25),(333,33,-2,24,29),(340,34,-5,25,34),
            (348,34,-6,25,35),(351,34,-5,23,33)])
        foot=parts[side+"Foot"]
        for j in range(4):
            x=20+j*12
            y=-39+abs(j-1.5)*2
            foot.loft([(t,s*x,y,w,w*1.25) for t,w in [(336,3),(341,6.2),(347,6.3),(351,5)]],
                      lambda x,y,t,c,r:"bone" if c>.28 else "shade",10,.85,"shade")
            foot.loft([(t,s*(x+dx),y+dy,w,w*1.2) for t,dx,dy,w in [
                (341,0,-4,2),(344,0,-7,4.8),(349,1,-9,4.5),(354,4,-14,.34)]],nail,10,.8,"dark")

def body(parts):
    skull(parts["Head"])
    trunk(parts["UpperTorso"],parts["LowerTorso"])
    limbs(parts)


def build():
    assert bpy.app.background
    out.mkdir(exist_ok=True,parents=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rig = armature("HornedFighter",layout,Vector((0,0,0)))
    mat = material()
    parts = {name:Piece() for name in layout}
    body(parts)
    for name,p in parts.items(): p.finish(name,rig,mat)
    configure()
    for area in bpy.context.screen.areas:
        if area.type=="VIEW_3D": area.spaces.active.region_3d.view_location=(0,0,1.5)
    bpy.context.view_layer.update()
    bpy.ops.wm.save_as_mainfile(filepath=str(out/"HornedFighterR15.blend"),compress=True)
    bpy.ops.export_scene.fbx(filepath=str(out/"HornedFighterR15.fbx"),axis_forward="-Z",axis_up="Y",
        apply_scale_options="FBX_SCALE_UNITS",add_leaf_bones=False,bake_anim=False,
        path_mode="COPY",embed_textures=True,use_triangles=True,use_mesh_modifiers=False)
    bpy.ops.export_scene.gltf(filepath=str(out/"HornedFighterR15.glb"),export_format="GLB",export_animations=False)
    motion()

def motion():
    from miniboss_base_motion import ClipSpec, build_sampler
    attacks = ["GroundBreak","ThornClaw"]
    for name,description in zip(attacks,["Golpe de ambos brazos contra el suelo.","Zarpazo cruzado de tres filos."]):
        library.CLIP_MAP[name] = ClipSpec(name,"Attack","Action",32,False,
            ((10,"Windup"),(18,"Impact")),description,17)
    library.PRESETS["horned"] = (library.PRESETS["heavy_13"][0]+attacks,"beast_brawler")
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
            slam=clip=="GroundBreak"
            bend=(-.23*wind+.67*hit) if slam else -.12*wind+.32*hit
            crouch=(.53*hit+.18*wind) if slam else .24*brace
            pose("LowerTorso",bend)
            for s,side in sides:
                pose(side+"UpperLeg",-crouch-bend,-s*.09*brace)
                pose(side+"LowerLeg",2*crouch)
                pose(side+"Foot",-crouch)
            if slam:
                pose("UpperTorso",-.14*wind+.22*hit)
                pose("Head",.27*wind-.40*hit)
                for s,side in sides:
                    pose(side+"UpperArm",-2.68*wind-1.01*hit,-s*.27*wind,s*.29*hit)
                    pose(side+"LowerArm",-.62*wind-.18*hit)
                    pose(side+"Hand",-.19*wind+.21*hit)
            else:
                turn=-.78*wind+.70*hit
                pose("UpperTorso",.1*brace,.14*wind,turn)
                pose("Head",-.17*hit,0,-.8*turn)
                pose("RightUpperArm",-.94*wind-1.44*hit,1.02*wind-.34*hit,.30*hit)
                pose("RightLowerArm",-.69*wind-.12*hit,0,.36*hit)
                pose("RightHand",.15*wind-.38*hit)
                pose("LeftUpperArm",-.65*wind+.59*hit,-.44*brace)
                pose("LeftLowerArm",-.61*brace)
            return q,Vector((0,-.64*hit,0))
        return sample
    def adapt(rot,pos,names,rig_height):
        if "UpperTorso" in rot: return rot,pos,"LowerTorso"
        return retarget(rot,pos,names,rig_height)
    library.build_sampler = sampler
    library.map_pose_to_rig = adapt
    sys.argv = [sys.argv[0],"--","--blend",str(out/"HornedFighterR15.blend"),"--out-dir",str(out/"Motion"),
                "--preset","horned","--foot-meshes","LeftFoot_Geo","RightFoot_Geo",
                "--export-fbx","--save-name","HornedFighterR15Motion","--fbx-scale","FBX_SCALE_UNITS"]
    library.main()

if __name__=="__main__":
    build()
