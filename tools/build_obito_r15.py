"""Obito en quince piezas rígidas. Ejecutar en Blender 5.3 en segundo plano."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from r6_body import Builder, ROOT, bpy, np, Vector, sin, cos, pi, tau, configure
from build_kabuto_r15 import armature, retarget
import apply_motion_to_character as library

folder = ROOT/"art/Bosses/Obito"
out = folder/"R15"
base = Vector((0,0,3.24))
layout = {
    "LowerTorso": ("HumanoidRootNode","Root",(0,0,3.24),(0,0,4.48)),
    "UpperTorso": ("LowerTorso","Waist",(0,0,4.48),(0,0,6.67)),
    "Head": ("UpperTorso","Neck",(0,0,6.67),(0,0,8.96)),
}
for s,side in [(1,"Left"),(-1,"Right")]:
    def joint(name,parent,motor,x,z,h):
        layout[side+name]=(parent,side+motor,(s*x,0,z),(s*x,0,h))
    joint("UpperArm","UpperTorso","Shoulder",2.19,5.88,4.65)
    joint("LowerArm",side+"UpperArm","Elbow",2.25,4.65,3.45)
    joint("Hand",side+"LowerArm","Wrist",2.29,3.45,2.89)
    joint("UpperLeg","LowerTorso","Hip",.94,3.24,1.98)
    joint("LowerLeg",side+"UpperLeg","Knee",.98,1.98,.46)
    joint("Foot",side+"LowerLeg","Ankle",1,.46,.08)

colors = dict(ink="0c0b10",cloth="272629",hem="922b32",shadow="19181c",
              hair="1d2025",tips="282c32",wrap="d9d5d0",shoe="37393f",
              toe="eec7a5",fold="bdb8b1",coal="111217",rim="62181f")
eye = (-.365,-.21)
mask_center = 7.27


def atlas():
    # Muestras para telas y calzado, espiral polar y bordado vectorial.
    pixels=np.zeros((1024,1024,4),dtype=np.float32)
    pixels[:,:,3]=1
    for i,c in enumerate(colors.values()):
        y,x=divmod(i,8)
        pixels[128*y:128*y+128,128*x:128*x+128,:3]=np.array(list(bytes.fromhex(c)))*np.linspace(.86,1.06,128)[:,None,None]

    z,x=np.mgrid[-1.5:1.5:768j,-1.15:1.15:512j]
    r=np.hypot(x-eye[0],z-eye[1])
    a=np.arctan2(z-eye[1],x-eye[0])
    phase=8*(a+4.9*r**.54)
    dist=np.abs((phase+pi)%tau-pi)
    groove=np.clip((dist-.21-.17/(r+.23))/.15,0,1)
    light=1+.038*z-.12*r+.10*np.cos(phase-1.45)+.055*np.sin(phase/2)
    orange=np.array([255,128,18])*light[:,:,None]
    pixels[256:,:512,:3]=[27,12,5]+(orange-[27,12,5])*groove[:,:,None]
    # Perfil de la nube en coordenadas relativas al recuadro de la lámina.
    path=[(0,86),(37,99),(54,83),(68,60),(83,34),(111,24),(143,31),
          (156,-13),(251,-10),(254,48),(317,32),(354,119),(299,148),
          (286,155),(266,157),(242,152),(224,207),(116,214),(101,155),
          (48,161),(9,132),(0,86)]
    t=np.linspace(0,1,42,endpoint=False)[:,None]
    curve=[]
    for i in range(0,len(path)-1,3):
        a,b,c,d=np.array(path[i:i+4])
        curve.extend((1-t)**3*a+3*(1-t)**2*t*b+3*(1-t)*t*t*c+t**3*d)
    cloud=np.zeros((480,512),bool)
    edge=np.zeros_like(cloud)
    poly=np.array([(round(38+1.32*x),round(374-1.32*y)) for x,y in curve])
    yy,xx=np.ogrid[-15:16,-15:16]
    for (x,y),(u,v) in zip(poly,np.roll(poly,-1,axis=0)):
        for j in range(min(y,v),max(y,v)):
            cloud[j,:round(x+(j-y)*(u-x)/(v-y))]^=True
        for f in np.arange(0,1,.2):
            h,k=round(y+f*(v-y)),round(x+f*(u-x))
            edge[h-15:h+16,k-15:k+16]|=xx*xx+yy*yy<14**2
    patch=pixels[384:864,512:,:3]
    patch[:]=[38,37,40]
    patch[edge]=[251,249,245]
    patch[cloud]=[158,41,46]
    patch*=np.linspace(.91,1.04,480)[:,None,None]
    rgb=pixels[:,:,:3].clip(0,255)/255
    pixels[:,:,:3]=np.where(rgb<=.04045,rgb/12.92,((rgb+.055)/1.055)**2.4)
    im=bpy.data.images.new("Atlas",1024,1024,alpha=False,float_buffer=True)
    im.pixels.foreach_set(pixels.ravel())
    im.filepath_raw=str(out/"Outfit.png")
    im.file_format="PNG"
    im.save()
    image=bpy.data.images.load(im.filepath_raw)
    image.pack()
    bpy.data.images.remove(im)
    mat=bpy.data.materials.new("Obito")
    mat.use_nodes=True
    nodes=mat.node_tree.nodes
    shader=next(n for n in nodes if n.type=="BSDF_PRINCIPLED")
    shader.inputs["Roughness"].default_value=.82
    shader.inputs["Specular IOR Level"].default_value=.19
    tex=nodes.new("ShaderNodeTexImage")
    tex.image=image
    tex.location=(-370,280)
    mat.node_tree.links.new(tex.outputs[0],shader.inputs["Base Color"])
    nodes.active=tex
    return mat


class Costume(Builder):
    def __init__(self):
        self.rig=armature("Obito",layout,base)
        self.colors=list(colors)
        self.mat=atlas()
        self.parts={}
        self.group("Obito")

    def start(self,name):
        if name+"_Geo" in self.parts:
            self.name=name+"_Geo"
            self.skin=name
            return
        self.part(name+"_Geo",name,lambda p:p-base)

    def mapped(self,rings,mapping,wrap=True):
        n=len(rings[0])
        closed=rings[0] is rings[-1]
        verts=sum(rings[:-1] if closed else rings,[])
        faces=[]
        uvs=[]
        for i in range(len(rings)-1):
            for j in range(n if wrap else n-1):
                a,b=i*n+j,i*n+(j+1)%n
                face=(a,b,(b+n)%len(verts),(a+n)%len(verts))
                faces.append(face)
                for k in face:
                    u,v=mapping(verts[k],i,j,k%n)
                    uvs.append((u/1024,v/1024))
        if not closed:
            for cap in [tuple(reversed(range(n))),tuple(range(len(verts)-n,len(verts)))]:
                faces.append(cap)
                uvs.extend([(.18,.06)]*n)
        self.solid(verts,faces,"cloth")
        self.parts[self.name][-1][-len(uvs):]=uvs


def head(b):
    b.start("Head")
    angles=[i*tau/48 for i in range(48)]
    b.loft([[(r*sin(a),.08-r*.95*cos(a),z) for a in angles] for z,r in
            [(6.32,.52),(6.78,.9),(7.5,1.01),(7.98,1.0),(8.42,.8),(8.62,.46),(8.65,.14)]],"coal")
    # Mechones en dos coronas con puntas alternas, también en la nuca.
    for k,(n,h,r) in enumerate([(17,7.91,1.22),(14,8.30,1.085)]):
        for i in range(n):
            a=(i+k*.45)*tau/n
            d=Vector((sin(a),-cos(a),0))
            t=Vector((cos(a),sin(a),0))
            center=Vector((0,.1,h+.06*sin(i*5)))
            tip=center+d*(r+.068*sin(i*2.8))+t*.14+Vector((0,0,.05+.26*k+.127*cos(i*3)))
            b.loft([[center+d*radius+t*(w*cos(j*tau/6))+Vector((0,0,w*sin(j*tau/6))) for j in range(6)]
                    for radius,w in [(.32,.30),(.78-.2*k,.34)]]+
                    [[tip+t*(.026*cos(j*tau/6))+Vector((0,0,.026*sin(j*tau/6))) for j in range(6)]],
                    "tips" if k else "hair")
    b.tube((0,.08,8.26),(.04,.13,8.99),.6,"tips",9,.026)
    for s in [-1,1]:
        b.tube((.2*s,0,8.32),(.46*s,.03,8.91),.37,"tips",7,.023)
        b.tube((.72*s,0,7.72),(1.18*s,.05,7.67),.31,"hair",7,.018)
    b.tube((0,-.54,7.32),(0,-1.09,7.32),.84,"coal",32,.64)
    # Máscara convexa con abertura real y canto negro, detrás queda la capucha.
    def shell(f,depth):
        ring=[]
        for a in angles:
            x,z=sin(a)*(1+.145*cos(a)),cos(a)
            x,z=eye[0]+f*(x-eye[0]),eye[1]+f*(z-eye[1])
            ring.append((.925*x,-1.33+.32*x*x+.265*z*z+depth,mask_center+1.16*z))
        return ring
    rings=[shell(.14,.145),shell(.14,0),shell(.17,-.008),shell(.30,0),
           shell(.5,0),shell(.7,0),shell(.91,0),shell(.945,.01),shell(1,.057),shell(1,.173)]
    rings.append(rings[0])
    def uv(p,i,j,k):
        if i<2 or i>=7:
            return 62,63
        return 256+p[0]/.925*222,640+(p[2]-mask_center)/1.16*255
    b.mapped(rings,uv)
    b.tube((-.336,-1.08,7.02),(-.336,-1.17,7.02),.215,"ink",24)



def power(x,p=.55):
    return np.sign(x)*abs(x)**p if abs(x)>1e-7 else 0


def trim(b,s,rows):
    rings=[]
    for z,gap,d in rows:
        x=s*gap
        rings.append([(x+s*u,-d+v,z) for u,v in [(-.014,.024),(.119,.024),(.119,-.058),(-.014,-.058)]])
    b.loft(rings,"ink")
    b.loft([[(p[0]+s*(.017 if j in (0,3) else -.017),p[1]-.012,p[2])
             for j,p in enumerate(ring)] for ring in rings],"hem")


def body(b):
    def fabric(p,i,j,k):
        x,y,z=p
        front=j<10 or j>=30
        u=x if front else -x
        return 768+np.clip(u*206,-251,251),624+np.clip((z-(3.80 if front else 4.27))*210,-235,235)
    for name,rows in [
        ("UpperTorso",[(4.46,1.59,.984),(4.59,1.61,.99),(5.20,1.59,.99),(6.06,1.55,.96),(6.16,1.45,.89)]),
        ("LowerTorso",[(3.04,1.72,1.02),(3.23,1.71,1.02),(3.75,1.65,1),(4.40,1.61,.99),(4.5,1.599,.986)])]:
        b.start(name)
        b.mapped([[(w*power(sin(j*tau/40)),-d*power(cos(j*tau/40)),z) for j in range(40)]
                  for z,w,d in rows],fabric)
        trim(b,1,[(z,-.052,d) for z,w,d in rows])
    b.start("UpperTorso")
    def collar(z,w,d):
        return [(w*power(sin(a),.8),-d*power(cos(a),.76),z-.27*max(cos(a),0)**4)
                for a in [j*tau/48 for j in range(48)]]
    rings=[collar(z,w,d) for z,w,d in [(6.13,1.37,1.04),(6.21,1.44,1.09),(6.84,1.58,1.34),
            (6.94,1.60,1.37),(7.01,1.57,1.36),(7.01,1.44,1.25),(6.86,1.41,1.23),(6.11,1.21,.87)]]
    def color(p,i,j,k):
        t=[0,1,2,0,0,11,3,0][i]
        return 64+128*(t%8),72+128*(t//8)
    b.mapped(rings+[rings[0]],color)
    trim(b,1,[(5.86,-.052,1.04),(6.02,-.052,1.13),(6.73,-.052,1.39)])
    for s,side in [(1,"Left"),(-1,"Right")]:
        for name,lo,hi,w,x in [("UpperArm",4.625,6.13,1.42,2.22),("LowerArm",3.43,4.68,1.44,2.27),
                                ("Hand",2.89,3.48,1.45,2.30)]:
            b.start(side+name)
            if name=="Hand":
                b.block(s*x,0,3.18,w,1.76,.58,"ink",.17)
                b.block(s*x,0,3.17,w+.012,1.78,.42,"hem",.12)
                b.block(s*x,0,3.43,w,1.76,.14,"cloth",.05)
            else:
                b.block(s*x,0,(lo+hi)/2,w,1.76,hi-lo,"cloth",.11 if name=="LowerArm" else .18,skew=-s*.036)
        b.start(side+"UpperLeg")
        b.block(s*.94,0,2.66,1.36,1.43,1.50,"shadow",.115)
        # Cada faldón gira con su muslo. Las franjas rojas se separan hacia el bajo.
        rows=[(.87,2.19,1.40),(.95,2.23,1.445),(1.28,2.15,1.39),
              (2.05,1.96,1.22),(2.75,1.79,1.09),(3.12,1.715,1.017)]
        def panel(z,w,d):
            return [(s*w*power(sin(a),.62),-d*power(cos(a),.55),z+.126*sin(a)**2)
                    for a in [j*pi/32 for j in range(33)]]
        def embroidery(p,i,j,k):
            x,y,z=p
            if j==32 or i==0:
                return 65,62
            arc=s*(k*pi/32-pi/2)
            return 768+np.clip(arc*218,-251,251),624+np.clip((z-2.04)*222,-235,235)
        b.mapped([panel(*row) for row in rows],embroidery)
        trim(b,s,[(z,.24*(3.12-z)/2.25,d) for z,w,d in rows])
        b.start(side+"LowerLeg")
        b.block(s*.99,0,1.32,1.24,1.34,1.6,"shadow",.1)
        b.block(s*.99,0,.82,1.26,1.39,.88,"wrap",.086)
        b.block(s*.99,0,.645,1.267,1.397,.035,"fold",.01,tilt=.032*s)
        b.start(side+"Foot")
        b.block(s*1,-.09,.115,1.37,1.7,.23,"ink",.082)
        b.block(s*1,-.078,.302,1.35,1.53,.32,"shoe",.074)
        b.block(s*1,-.806,.216,.878,.163,.30,"ink",.073)
        for j,w in enumerate([.257,.219,.18,.142]):
            b.block(s*(.723+j*.212),-.873,.222-.018*j,w,.10,.205-.019*j,"toe",.048)


def build():
    assert bpy.app.background
    out.mkdir(parents=True,exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    b=Costume()
    head(b)
    body(b)
    b.finish()
    configure()
    for area in bpy.context.screen.areas:
        if area.type=="VIEW_3D":
            area.spaces.active.region_3d.view_location=(0,0,1.25)
    bpy.context.view_layer.update()
    bpy.ops.wm.save_as_mainfile(filepath=str(out/"ObitoR15.blend"),compress=True)
    bpy.ops.export_scene.fbx(filepath=str(out/"ObitoR15.fbx"),axis_forward="-Z",axis_up="Y",
        apply_scale_options="FBX_SCALE_UNITS",add_leaf_bones=False,bake_anim=False,
        path_mode="COPY",embed_textures=True,use_triangles=True,use_mesh_modifiers=False)
    bpy.ops.export_scene.gltf(filepath=str(out/"ObitoR15.glb"),export_format="GLB",export_animations=False)
    library.map_pose_to_rig=retarget
    sys.argv=[sys.argv[0],"--","--blend",str(out/"ObitoR15.blend"),"--out-dir",str(out/"Motion"),
              "--preset","agile_male","--foot-meshes","LeftFoot_Geo","RightFoot_Geo",
              "--export-fbx","--save-name","ObitoR15Motion","--fbx-scale","FBX_SCALE_UNITS"]
    library.main()


if __name__=="__main__":
    build()
