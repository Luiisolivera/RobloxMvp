"""Plantilla de proporciones R6 con articulaciones de la biblioteca de 17 huesos."""
import math
from math import sin, cos, tau, pi
from pathlib import Path
import bpy
import bmesh
import numpy as np
from mathutils import Vector, Matrix, Quaternion

ROOT = Path(__file__).resolve().parents[1]
SIDES = [(1, ".L"), (-1, ".R")]
SHOULDER = 2.24
ARM_Z = 6.33
HIP = 3.52
KNEE = 1.78
ANKLE = .51


def skeleton():
    arm = bpy.data.armatures.new("R6_17")
    rig = bpy.data.objects.new("R6_17", arm)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    rig.show_in_front = False
    arm.display_type = "STICK"
    bpy.ops.object.mode_set(mode="EDIT")

    def bone(name, parent, start, end):
        b = arm.edit_bones.new(name)
        b.head, b.tail = start, end
        if parent:
            b.parent = arm.edit_bones[parent]

    bone("Root", None, (0,0,HIP), (0,0,3.97))
    bone("Spine", "Root", (0,0,3.97), (0,0,6.95))
    bone("Head", "Spine", (0,0,6.95), (0,0,8.96))
    bone("Mane", "Head", (-.92,.42,8.25), (-2.65,.65,7.82))
    bone("Mantle", "Root", (-.88,-.87,4.03), (-.97,-1,2.91))
    for s, suffix in SIDES:
        a = lambda d: (s*(SHOULDER+d),0,ARM_Z)
        bone("UpperArm"+suffix,"Spine",a(0),a(1.18))
        bone("Forearm"+suffix,"UpperArm"+suffix,a(1.18),a(2.30))
        bone("Hand"+suffix,"Forearm"+suffix,a(2.30),a(2.89))
        leg = lambda z: (s*(.81+(HIP-z)*.088),0,z)
        bone("Thigh"+suffix,"Root",leg(HIP),leg(KNEE))
        bone("Shin"+suffix,"Thigh"+suffix,leg(KNEE),leg(ANKLE))
        bone("Foot"+suffix,"Shin"+suffix,leg(ANKLE),(s*1.1,-1,.29))
    bpy.ops.object.mode_set(mode="OBJECT")
    return rig


def mix(a, b, t):
    t = max(0.,min(1.,t))
    return {k:v for k,v in ((a,1-t),(b,t)) if v > 1e-6}


def leg_x(side,z):
    return side*(.81+(HIP-z)*.088)


def leg_skin(suffix):
    return lambda p: mix("Thigh"+suffix,"Shin"+suffix,(KNEE+.41-p.z)/.82)


def arm_skin(suffix):
    def weights(p):
        d = ARM_Z-p.z
        if d < 1.8:
            return mix("UpperArm"+suffix, "Forearm"+suffix, (d-.79)/.78)
        return mix("Forearm"+suffix, "Hand"+suffix, (d-2.09)/.42)
    return weights


def arm_bind(s):
    center = Vector((s*SHOULDER,0,ARM_Z))
    return lambda p: center + Matrix.Rotation(-s*pi/2,3,"Y") @ (p-center)


def display_pose(rig):
    for s, suffix in SIDES:
        b = rig.pose.bones["UpperArm"+suffix]
        q = b.bone.matrix_local.to_quaternion()
        b.rotation_quaternion = q.inverted() @ Quaternion((0,1,0),s*math.radians(87)) @ q
    bpy.context.view_layer.update()


def atlas(folder, colors):
    # Las coordenadas de cada isla quedan dentro de la muestra con margen para mipmaps.
    assert len(colors) <= 64
    pixels = np.ones((1024,1024,4),dtype=np.float32)
    for i,c in enumerate(colors.values()):
        rgb = np.array(list(bytes.fromhex(c)))/255.
        stripe = np.linspace(.81,1.055,128)[:,None,None]
        rgb = np.clip(rgb*stripe,0,1)
        y,x = divmod(i,8)
        pixels[y*128:y*128+128,x*128:x*128+128,:3] = np.where(rgb<=.04045,rgb/12.92,((rgb+.055)/1.055)**2.4)
    texture = bpy.data.images.new("Outfit",1024,1024,alpha=False,float_buffer=True)
    texture.pixels.foreach_set(pixels.reshape(-1))
    texture.filepath_raw = str(folder/"Outfit.png")
    texture.file_format = "PNG"
    texture.save()
    image = bpy.data.images.load(texture.filepath_raw)
    bpy.data.images.remove(texture)
    image.pack()
    mat = bpy.data.materials.new("Costume")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    shader = next(n for n in nodes if n.type=="BSDF_PRINCIPLED")
    shader.inputs["Roughness"].default_value = .83
    shader.inputs["Specular IOR Level"].default_value = .17
    tex = nodes.new("ShaderNodeTexImage")
    tex.location = (-370,280)
    tex.image = image
    mat.node_tree.links.new(tex.outputs[0],shader.inputs["Base Color"])
    nodes.active = tex
    return mat


class Builder:
    def __init__(self,folder,colors):
        self.rig = skeleton()
        self.mat = atlas(folder, colors)
        self.colors = list(colors)
        self.parts = {}
        self.group("Body")

    def group(self,name):
        self.collection = bpy.data.collections.new(name)
        bpy.context.scene.collection.children.link(self.collection)

    def part(self,name,skin,transform=None):
        self.name,self.skin,self.transform = name,skin,transform
        self.parts[name] = (self.collection,[],[],[],[],[])

    def solid(self,points,faces,colors):
        _,verts,polys,weights,tiles,uvs = self.parts[self.name]
        start = len(verts)
        points = list(map(Vector,points))
        for p in points:
            weights.append(self.skin(p) if callable(self.skin) else {self.skin:1})
            verts.append(self.transform(p) if self.transform else p)
        lo = min(p.z for p in points)
        h = max(1e-5,max(p.z for p in points)-lo)
        for i,face in enumerate(faces):
            polys.append(tuple(start+j for j in face))
            tile = self.colors.index(colors if isinstance(colors,str) else colors[i])
            tiles.append(tile)
            for j in face:
                p = points[j]
                uvs.append(((tile%8+.5+.29*sin(p.x+p.y))/8,(tile//8+.18+.72*(p.z-lo)/h)/8))

    def loft(self,rings,color):
        n = len(rings[0])
        faces = [tuple(range(n))[::-1]]
        cols = [color if isinstance(color,str) else color[0]]
        for i in range(len(rings)-1):
            for j in range(n):
                a,b = i*n+j,i*n+(j+1)%n
                faces.append((a,b,b+n,a+n))
                cols.append(color if isinstance(color,str) else color[i])
        faces.append(tuple(range(n*(len(rings)-1),n*len(rings))))
        self.solid(sum(rings,[]),faces,cols+[cols[-1]])

    def block(self,x,y,z,w,d,h,c,r=.09,tilt=0,skew=0,slope=0,cuts=()):
        r = min(r,w*.45,d*.45,h*.32)
        rings = []
        for dz,cut in [(-h/2,r*.74),(-h/2+r*.74,0),*((level-z,0) for level in cuts),(h/2-r*.74,0),(h/2,r*.74)]:
            a,b,t = w/2-cut,d/2-cut,max(.001,r-cut)
            rings.append([(x+u+skew*dz,y+v,z+dz+tilt*u+slope*v) for u,v in
                          [(-a+t,-b),(a-t,-b),(a,-b+t),(a,b-t),(a-t,b),(-a+t,b),(-a,b-t),(-a,-b+t)]])
        self.loft(rings,c)

    def plate(self,xy,y,depth,color):
        self.loft([[(x,y+offset,z) for x,z in xy] for offset in [-depth*.5,depth*.5]],color)

    def tube(self,a,b,r,c,n=12,tip=None):
        a,b = Vector(a),Vector(b)
        axis = (b-a).normalized()
        u = axis.orthogonal().normalized()
        v = axis.cross(u)
        self.loft([[p+radius*(u*cos(t*tau/n)+v*sin(t*tau/n)) for t in range(n)]
                   for p,radius in [(a,r),(b,tip if tip is not None else r)]],c)

    def finish(self):
        for name,(collection,verts,faces,weights,tiles,uvs) in self.parts.items():
            mesh = bpy.data.meshes.new(name)
            mesh.from_pydata(verts,[],faces)
            uv = mesh.uv_layers.new()
            uv.data.foreach_set("uv",np.asarray(uvs,dtype=np.float32).ravel())
            bm = bmesh.new()
            bm.from_mesh(mesh)
            bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
            bm.to_mesh(mesh)
            bm.free()
            mesh.update()
            obj = bpy.data.objects.new(name,mesh)
            collection.objects.link(obj)
            mesh.materials.append(self.mat)
            obj.parent = self.rig
            groups = {}
            for i,wt in enumerate(weights):
                for k,w in wt.items():
                    if k not in groups:
                        groups[k] = obj.vertex_groups.new(name=k)
                    groups[k].add([i],w,"REPLACE")
            obj.modifiers.new("Rig","ARMATURE").object = self.rig
        self.parts.clear()


def body(b,plain=False):
    b.part("Torso","Spine")
    b.block(0,0,5.40,3.04,1.51,3.12,"neutral" if plain else "cloth",.13)
    b.part("Waist","Root")
    b.block(0,0,3.75,3.05,1.52,.65,"neutral" if plain else "pants")
    b.part("Head","Head")
    b.block(0,0,7.91,2.01,1.87,1.98,"skin",.31)
    for s,side in SIDES:
        b.part("Arm"+side,arm_skin(side),arm_bind(s))
        b.block(s*SHOULDER,0,5.19,1.39,1.43,3.48,"skin",.11,cuts=(3.8,4.04,4.25,4.77,5.15,5.54))
        b.part("Leg"+side,leg_skin(side))
        # Anillos adicionales en la rodilla para flexionar sin separar las piezas.
        rings = []
        for z in [.41,.48,1.38,1.78,2.18,3.48,3.58]:
            a = .72 if z not in (.41,3.58) else .65
            rings.append([(leg_x(s,z)+x,y,z) for x,y in
                          [(-a+.09,-a),(a-.09,-a),(a,-a+.09),(a,a-.09),
                           (a-.09,a),(-a+.09,a),(-a,a-.09),(-a,-a+.09)]])
        b.loft(rings,"neutral" if plain else "pants")
        if plain:
            b.part("Foot"+side,"Foot"+side)
            b.block(s*1.08,-.06,.275,1.46,1.6,.55,"neutral")


def configure():
    sc = bpy.context.scene
    sc.render.fps = 30
    sc.view_settings.view_transform = "Standard"
    sc.render.engine = "BLENDER_WORKBENCH"
    for sh in [sc.display.shading]+[a.spaces.active.shading for a in bpy.context.screen.areas if a.type=="VIEW_3D"]:
        sh.light = "STUDIO"
        sh.color_type = "TEXTURE"
        sh.show_object_outline = True
        sh.object_outline_color = (.008,.009,.014)
        sh.show_cavity = True
        sh.cavity_type = "WORLD"
        sh.curvature_ridge_factor = .45
        sh.cavity_ridge_factor = .3
        sh.cavity_valley_factor = 1.3
    for area in bpy.context.screen.areas:
        if area.type=="VIEW_3D":
            space = area.spaces.active
            space.overlay.show_overlays = False
            view = space.region_3d
            view.view_location = (0,0,5)
            view.view_distance = 16
            view.view_rotation = Vector((-.41,1,-.18)).to_track_quat("-Z","Y")
            view.view_perspective = "ORTHO"
    bpy.context.preferences.filepaths.save_version = 0

