"""Choso R15. Volúmenes medidos sobre la ficha, eje frontal -Y y pivote en la cadera."""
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

out = ROOT / "art/Bosses/Choso/R15"
unit = 9/331
sides = [(1,"Left"),(-1,"Right")]
layout = {}

def point(x,y,t):
    return (x*unit,y*unit,(240-t)*unit)

def joint(name,parent,motor,x,y,t,end):
    layout[name] = (parent,motor,point(x,y,t),point(x,y,end))

joint("LowerTorso","HumanoidRootNode","Root",0,0,240,211)
joint("UpperTorso","LowerTorso","Waist",0,0,211,123)
joint("Head","UpperTorso","Neck",0,-3,122,46)
for s,side in sides:
    joint(side+"UpperArm","UpperTorso",side+"Shoulder",s*72,0,148,190)
    joint(side+"LowerArm",side+"UpperArm",side+"Elbow",s*80,0,190,229)
    joint(side+"Hand",side+"LowerArm",side+"Wrist",s*82,-2,229,249)
    joint(side+"UpperLeg","LowerTorso",side+"Hip",s*28,0,240,281)
    joint(side+"LowerLeg",side+"UpperLeg",side+"Knee",s*32,-2,281,319)
    joint(side+"Foot",side+"LowerLeg",side+"Ankle",s*35,0,319,349)

colors=dict(hair="392622",strand="513832",shine="69483b",deep="24191a",ink="140f14",
            bone="edeae2",fold="b7aea4",skin="f4d8bf",tan="c99882",leather="58392d",
            sole="291e1c",wrap="503459",shade="301f39",silk="684374",lace="34211b")

def material():
    # El atlas conserva los píxeles de las vistas sin volver a pintar los detalles de la ficha.
    src = bpy.data.images.load(str(out.parent/"Reference.png"))
    assert tuple(src.size)==(1344,756)
    buf = np.empty(1344*756*4,np.float32)
    src.pixels.foreach_get(buf)
    atlas = np.ones((1024,1024,4),np.float32)
    sheet = buf.reshape(756,1344,4)[::-1]
    for x0,x1 in [(68,302),(430,532),(648,882)]:
        atlas[40:355,x0:x1]=sheet[40:355,x0:x1]
    atlas[76:189,904:1024]=sheet[76:189,951:1071]
    for i,c in enumerate(colors.values()):
        atlas[800:864,i*64:i*64+64,:3] = np.array(list(bytes.fromhex(c)))/255
    img = bpy.data.images.new("ChosoAtlas",1024,1024,alpha=False)
    img.pixels.foreach_set(atlas[::-1].copy().ravel())
    img.filepath_raw = str(out/"ChosoAtlas.png")
    img.file_format = "PNG"
    img.save()
    img.pack()
    bpy.data.images.remove(src)
    mat = bpy.data.materials.new("Choso")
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
            samples=[]
            for i in ids:
                x,y,t = self.vertices[offset+i]
                if seg<0:
                    uv = cap
                elif callable(paint):
                    uv = paint(x,y,t,cos((seg+.5)*2*pi/n),rows[i//n])
                else:
                    uv = paint
                samples.append(uv)
            # Una cara no debe interpolar entre islas del atlas.
            if any(isinstance(p,str) for p in samples):
                samples=[next(p for p in samples if isinstance(p,str))]*len(samples)
            elif max(p[0] for p in samples)-min(p[0] for p in samples)>100:
                samples=[(185+clamp(self.vertices[offset+i][0],-26,26),clamp(self.vertices[offset+i][2],70,122)) for i in ids]
            for uv in samples:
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


def hair(head):
    # Mechones cónicos curvados en el espacio. La luz de cada cara se guarda en el atlas.
    def lock(points,width,thickness=1):
        p,q,r=map(Vector,points)
        start=len(head.vertices)
        n=10
        for u,w in [(0,.68),(.2,1),(.45,.84),(.72,.43),(.91,.16),(1,.024)]:
            pos=p*(1-u)**2+q*2*u*(1-u)+r*u*u
            tangent=((q-p)*(1-u)+(r-q)*u).normalized()
            normal=tangent.cross(Vector((0,1,0))).normalized()
            side=normal.cross(tangent)
            for j in range(n):
                v=pos+width*w*(normal*cos(2*pi*j/n)+side*thickness*sin(2*pi*j/n))
                head.vertices.append(tuple(v))
        def face(ids,color):
            head.faces.append([start+i for i in ids])
            head.uv.extend([(32+64*list(colors).index(color))/1024,1-832/1024]*len(ids))
        for level in range(5):
            for i,color in enumerate(("hair","strand","strand","hair","deep","deep","hair","shine","strand","hair")):
                j=level*n+i
                k=level*n+(i+1)%n
                face([j,k,k+n,j+n],color if level<4 else "deep")
        face(list(range(n)),"hair")
        face(list(range(5*n,6*n)),"deep")

    for s,_ in sides:
        # Dos coletas abiertas en abanico y con puntas a distintas profundidades.
        for i,(x,y,t,dx,dt,w) in enumerate([
             (16,26,27,24,43,6),(31,28,22,29,43,8),(53,24,26,45,44,9),
             (65,21,45,54,56,8),(64,35,66,51,55,8),(53,26,81,46,64,7),
             (43,51,38,40,53,8),(32,55,71,37,54,9),(46,44,87,40,69,7),
             (56,10,54,46,47,6),(38,12,33,38,53,5)]):
            lock([(s*30,23,58),(s*dx,(y+24)/2,dt),(s*x,y,t)],w)
        # Flequillo y patillas en capas delante del cráneo.
        for x,y,t,mx,my,mt,w in [
             (34,-21,91,37,-31,58,6),(44,-11,81,31,-25,58,6),
             (49,-3,72,31,-22,61,5),(34,-13,100,38,-16,73,5),
             (23,-37,88,24,-42,60,3.3),(9,-42,84,7,-45,65,2.2)]:
            lock([(s*4,-28,57),(s*mx,my,mt),(s*x,y,t)],w,.68)
        lock([(s*1,-31,61),(s*20,-41,41),(s*41,-21,77)],6,.66)
        lock([(s*1,-34,64),(s*21,-45,51),(s*34,-30,80)],4,.75)

def skull(head):
    def face(x,y,t,c,row):
        if c>.47:
            if t<=64: return "hair"
            if t<=114:
                return (964+clamp(x*1.69,-50,50),clamp(143+(t-94)*1.91,80,184))
            return (185+clamp(x,-26,26),clamp(t,69,122))
        if c<-.4: return (765-x*.97,clamp(t,52+.012*x*x,109))
        if y< -2 and t>83+max(0,21+y)*1.12: return "skin" if t<107 else "tan"
        return (clamp(484-y*.86,455,486),clamp(t,59,101))
    head.loft([(t,0,y,w,d) for t,y,w,d in [
        (46,2,6,7),(48,2,17,19),(52,2,24,25),(58,1,31,32),(64,0,35,36),
        (72,0,36,39),(80,0,36,40),(86,0,35,40),(93,0,34,40),(99,0,33,40),
        (105,-1,32,39),(110,-3,31,36),(114,-5,29,34),(118,-8,26,30),
        (122,-11,21,26),(126,-13,13,21)]],face,48,.64,"hair")
    for s,_ in sides:
        head.loft([(t,33*s,-7,w,d) for t,w,d in [(89,2,3),(92,4,6),(100,4,5),(106,2,3)]],
                  lambda x,y,t,c,r:"skin" if c>.3 else "tan",12,1,"tan")
    hair(head)

def trunk(upper,lower):
    def cloth(x,y,t,c,r):
        if abs(c)<.32:
            return (clamp(474-.76*y,446,503),clamp(t,134,229)) if t<=230 else "shade"
        return (185+.985*x,clamp(t,133,276-.004*x*x)) if c>0 else (765-.985*x,clamp(t,134,276-.004*x*x))
    upper.loft([(t,0,0,w,d) for t,w,d in [(126,29,24),(131,52,30),(136,59,34),
        (148,58,36),(167,54,37),(185,50,36),(201,50,34),(209,47,32),(217,43,29)]],cloth,36,.57,"shade")
    # El cuello ancho cae en V por delante y sube hacia la nuca.
    def scarf(x,y,t,c,r):
        if abs(c)<.4: return (clamp(481-.87*y,451,515),clamp(t,120,136))
        if c>0: return (185+x*.94,clamp(t+2,128-.005*x*x,151-.008*x*x))
        return (765-.92*x,clamp(t,112,145-.004*x*x))
    upper.loft([(t,0,-2,w,d) for t,w,d in [(113,32,33),(115,40,40),(118,42,42),
          (123,40,42),(125,42,44),(130,45,46),(135,44,45),(139,38,41),(141,32,37)]],
          scarf,40,.78,"shade",lambda x,y,t:(x,y,t+14*max(0,-y/48)**3))
    lower.loft([(t,0,0,w,d) for t,w,d in [(206,45,32),(211,48,35),(216,47,35),
          (221,48,36),(227,47,35),(232,46,33),(234,42,31)]],cloth,36,.54,"shade")
    # Dos faldones independientes dejan libres las piernas al correr.
    for z in [-1,1]:
        lower.loft([(t,0,z*y,w,d) for t,y,w,d in [(228,29,45,6),(237,34,44,6),
            (251,39,39,6),(269,44,34,5),(275,44,29,4),(279,44,12,3)]],
            lambda x,y,t,c,r:cloth(x,y,t,-z,r) if c*z<0 else "shade",28,.68,"shade",
            lambda x,y,t:(x,y-z*5*(x/45)**2,t-7*(x/36)**2*max(0,(t-230)/49)))
    lower.loft([(227,0,0,44,29),(240,0,0,48,30),(253,0,0,48,30),(261,0,0,41,27)],"fold",24,.61)

def limbs(parts,s,side):
    def limb(key,rows,paint,cap="fold",k=.55,warp=None):
        parts[side+key].loft([(t,x*s,y,w,d) for t,x,y,w,d in rows],paint,24,k,cap,warp)
    def sleeve(x,y,t,c,r):
        if r[0]>=232: return "fold"
        if abs(c)<.44:
            return (clamp(476-y*.92,460,498),clamp(t,140,227))
        low=np.interp(t,[135,160,185,206,232],[58,55,51,52,54])
        high=np.interp(t,[135,160,185,206,232],[90,95,99,105,111])
        u=s*clamp(abs(x),low,high)
        if c>0: return (185+u,clamp(t,138,230-.0046*(x-62*s)**2))
        return (765-u*.95,clamp(t,138,228))
    limb("UpperArm",[(136,73,0,17,23),(138,74,0,20,26),(146,74,0,21,28),
        (169,76,0,21,29),(186,78,0,23,30),(194,79,0,22,28),(203,80,0,17,23)],sleeve,k=.35)
    limb("LowerArm",[(178,79,0,17,22),(187,79,0,22,29),(197,80,0,24,31),
        (214,82,0,27,34),(229,84,0,29,37),(232,84,0,29,37),(234,84,0,26,34)],
        sleeve,k=.45,warp=lambda x,y,t:(x,y,t-5*(s*x-84)/29*max(0,(t-190)/44)))
    limb("Hand",[(217,82,-2,20,21),(231,82,-2,24,24),(246,82,-2,24,24),
        (249,82,-2,22,22)],lambda x,y,t,c,r:"skin" if c>.15 and t<248 else "tan","tan",.29,
        lambda x,y,t:(x,y,t-.12*(x*s-82)))
    def trousers(x,y,t,c,r):
        if t<282: return "bone" if c>-.7 else "fold"
        if abs(c)<.45:
            return (clamp(481-.85*y,460,503),clamp(t,283,314))
        f=(x-r[1])/r[3]*s
        low=np.interp(t,[238,260,282,299,313,320],[1,3,3,2,7,18])
        high=np.interp(t,[238,260,282,299,313,320],[45,52,57,62,53,47])
        u=s*(low+(high-low)*(.5+.455*f))
        return (185+u,clamp(t,238,317)) if c>0 else (765-u,clamp(t,238,316))
    limb("UpperLeg",[(231,25,0,20,24),(240,27,0,25,30),(253,28,0,27,33),
        (270,30,0,28,34),(281,31,0,28,34),(292,32,0,24,30)],trousers,k=.69)
    limb("LowerLeg",[(268,31,0,22,28),(279,31,0,27.8,34),(293,32,0,31,37),
        (299,32,0,32,37),(306,33,0,28,34),(314,33,0,22,29),(319,34,0,19,24),
        (322,34,0,19,23)],trousers,k=.72)
    def boot(x,y,t,c,r):
        if abs(c)<.54:
            return (clamp(479-y*.93,460,514),clamp(t,322,349))
        u=s*clamp(x*s,17,51)
        return (185+u,clamp(t,322,349)) if c>0 else (765-u*.9,clamp(t,325,349))
    limb("Foot",[(313,34,0,19,22),(322,34,0,21,24),(330,35,-2,22,26),(334,36,-7,23,31),
        (339,37,-11,24,35),(345,37,-11,24,35),(348,37,-11,23,34)],boot,"leather",.64)
    limb("Foot",[(345,37,-11,24,35),(347,37,-11,25,36),(351,37,-11,25,36),
        (353,37,-11,24,35)],"sole","ink",.59)
    for j in range(3):
        limb("Foot",[(t+3.7*j,36,-25-2.7*j,10,2) for t in (323,325)],"lace","deep",.5)

def body(parts):
    skull(parts["Head"])
    trunk(parts["UpperTorso"],parts["LowerTorso"])
    for s,side in sides: limbs(parts,s,side)

def build():
    assert bpy.app.background
    out.mkdir(exist_ok=True,parents=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rig = armature("Choso",layout,Vector((0,0,0)))
    mat = material()
    parts = {name:Piece() for name in layout}
    body(parts)
    for name,p in parts.items(): p.finish(name,rig,mat)
    configure()
    for area in bpy.context.screen.areas:
        if area.type=="VIEW_3D": area.spaces.active.region_3d.view_location=(0,0,1.5)
    bpy.context.view_layer.update()
    bpy.ops.wm.save_as_mainfile(filepath=str(out/"ChosoR15.blend"),compress=True)
    bpy.ops.export_scene.fbx(filepath=str(out/"ChosoR15.fbx"),axis_forward="-Z",axis_up="Y",
        apply_scale_options="FBX_SCALE_UNITS",add_leaf_bones=False,bake_anim=False,
        path_mode="COPY",embed_textures=True,use_triangles=True,use_mesh_modifiers=False)
    bpy.ops.export_scene.gltf(filepath=str(out/"ChosoR15.glb"),export_format="GLB",export_animations=False)
    motion()

def motion():
    from miniboss_base_motion import ClipSpec, build_sampler
    attacks = ["PiercingBlood","Supernova"]
    for name,description in zip(attacks,["Comprime sangre entre las palmas y dispara.","Abre los brazos y detona los núcleos."]):
        library.CLIP_MAP[name] = ClipSpec(name,"Attack","Action",39,False,
            ((13,"Convergence"),(21,"Impact")),description,20)
    library.PRESETS["choso"] = (library.PRESETS["agile_male"][0]+attacks,"shinobi_agile")
    def sampler(profile):
        normal = build_sampler(profile)
        def sample(clip,f):
            if clip not in attacks: return normal(clip,f)
            def ramp(a,b):
                t = max(0,min(1,(f-a)/(b-a)))
                return t*t*(3-2*t)
            gather = ramp(0,12)*(1-ramp(15,20))
            burst = ramp(15,20)*(1-ramp(23,39))
            brace = ramp(0,12)*(1-ramp(22,39))
            q = {name:Quaternion() for name in layout}
            def pose(name,x=0,y=0,z=0):
                q[name] = Euler((x,y,z)).to_quaternion()
            bend = -.09*gather+.17*burst
            pose("LowerTorso",bend)
            pose("UpperTorso",.13*gather+.06*burst)
            pose("Head",.07*gather-.19*burst)
            for s,side in sides:
                pose(side+"UpperLeg",-.34*brace-bend,-s*.13*brace)
                pose(side+"LowerLeg",.66*brace)
                pose(side+"Foot",-.32*brace)
                # Los antebrazos convergen hacia la línea central. El segundo ataque se abre en abanico.
                if clip==attacks[0]:
                    pose(side+"UpperArm",-.69*gather-1.71*burst,s*(.56*gather+.25*burst),-s*(.69*gather+.65*burst))
                    pose(side+"LowerArm",-1.45*gather-.06*burst,s*(.62*gather+.14*burst))
                    pose(side+"Hand",.42*gather,-s*.22*gather)
                else:
                    pose(side+"UpperArm",-.97*gather-1.94*burst,-s*(.16*gather+.22*burst),s*(1.29*burst-.56*gather))
                    pose(side+"LowerArm",-1.15*gather-.39*burst,s*.99*gather)
                    pose(side+"Hand",.36*gather+.67*burst,0,s*.4*burst)
            return q,Vector((0,-.25*burst,0))
        return sample
    def adapt(rot,pos,names,rig_height):
        if "UpperTorso" in rot: return rot,pos,"LowerTorso"
        return retarget(rot,pos,names,rig_height)
    library.build_sampler = sampler
    library.map_pose_to_rig = adapt
    sys.argv = [sys.argv[0],"--","--blend",str(out/"ChosoR15.blend"),"--out-dir",str(out/"Motion"),
                "--preset","choso","--foot-meshes","LeftFoot_Geo","RightFoot_Geo",
                "--export-fbx","--save-name","ChosoR15Motion","--fbx-scale","FBX_SCALE_UNITS"]
    library.main()

if __name__=="__main__":
    build()
