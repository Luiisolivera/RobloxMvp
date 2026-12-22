"""Construye la misma plantilla R6 en Blender, FBX y Roblox."""
from pathlib import Path
import math
import xml.etree.ElementTree as ET

import bpy
from mathutils import Matrix, Vector

OUT = Path(__file__).resolve().parents[1] / "art/Characters/AnimeBase"
OUT.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
palette = dict(Skin="EBB78F", Jacket="245763", Pants="303849", Hair="49343F",
               Trim="F5AD62", Sole="232938", Eye="223039", White="FFF2DC", Iris="419592")
materials = {}
for name, code in palette.items():
    rgb = [int(code[i:i+2], 16)/255 for i in (0, 2, 4)]
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*[v/12.92 if v <= .04045 else ((v+.055)/1.055)**2.4 for v in rgb], 1)
    mat.use_nodes = True
    mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = mat.diffuse_color
    materials[name] = mat

# Coordenadas en studs, con el frente hacia -Z en Studio.
pieces = {}
def piece(name, center, size, color, owner=None, roll=0):
    pieces[name] = (center, size, color, owner, roll)

piece("Torso", (0,3,0), (2,2,1), "Jacket")
piece("Head", (0,4.5,0), (1.36,1,1.06), "Skin")
for x, side in [(-1,"Left"), (1,"Right")]:
    arm, leg = side+" Arm", side+" Leg"
    piece(arm,(1.5*x,3,0),(1,2,1),"Skin")
    piece(leg,(.5*x,1,0),(1,2,1),"Pants")
    piece(side+"Sleeve",(1.5*x,3.58,0),(1.018,.88,1.018),"Jacket",arm)
    piece(side+"Cuff",(1.5*x,3.17,0),(1.023,.08,1.023),"Trim",arm)
    piece(side+"Boot",(.5*x,.23,0),(.998,.47,1.025),"Sole",leg)
    piece(side+"Eye",(x*.295,4.47,-.537),(.29,.184,.025),"White","Head")
    piece(side+"Iris",(x*.267,4.47,-.555),(.12,.17,.021),"Iris","Head")
    piece(side+"Pupil",(x*.267,4.48,-.569),(.055,.12,.018),"Eye","Head")
    piece(side+"Glint",(x*.267-.018,4.516,-.58),(.032,.032,.012),"White","Head")
    piece(side+"Lash",(x*.295,4.57,-.553),(.31,.037,.032),"Eye","Head",x*3)
piece("WaistTrim",(0,2.15,0),(2.012,.09,1.013),"Trim","Torso")
piece("Placket",(0,3.07,-.506),(.034,1.72,.018),"Trim","Torso")
piece("Collar",(0,3.94,0),(1.18,.18,1.02),"Sole","Torso")
piece("Smile",(0,4.23,-.54),(.16,.026,.02),"Hair","Head")
piece("HairCrown",(0,4.91,.01),(1.42,.27,1.10),"Hair","Head")
piece("HairBack",(0,4.64,.446),(1.42,.62,.26),"Hair","Head")
for i,(x,w,h,r) in enumerate([(-.54,.25,.30,-12),(-.29,.30,.24,-14),(-.02,.29,.34,-18),(.26,.30,.23,-17),(.54,.23,.28,-12)]):
    piece("Fringe"+str(i),(x,4.85-h/2,-.497),(w,h,.16),"Hair","Head",r)

# Las orientaciones locales son las usadas por las articulaciones clásicas R6.
root_rotation = Matrix(((-1,0,0),(0,0,1),(0,1,0)))
joints = [("RootJoint","HumanoidRootPart","Torso",(0,3,0),root_rotation),
          ("Neck","Torso","Head",(0,4,0),root_rotation)]
for x,side in [(-1,"Left"),(1,"Right")]:
    rotation = Matrix.Rotation(x*math.pi/2,3,"Y")
    joints.extend([(side+" Shoulder","Torso",side+" Arm",(x,3.5,0),rotation),
                   (side+" Hip","Torso",side+" Leg",(x,2,0),rotation)])
centers = {name:Vector(data[0]) for name,data in pieces.items()}
centers["HumanoidRootPart"] = Vector((0,3,0))

def blender_point(v):
    return Vector((-v[0],v[2],v[1]))

groups = {}
for group in ("Body","Outfit","Face","Hair"):
    groups[group]=bpy.data.collections.new(group)
    scene.collection.children.link(groups[group])
objects={}
for name,(pos,size,color,owner,roll) in pieces.items():
    bpy.ops.mesh.primitive_cube_add(size=1)
    obj=bpy.context.object
    obj.name=name
    for v in obj.data.vertices:
        v.co.x*=size[0]
        v.co.y*=size[2]
        v.co.z*=size[1]
    obj.location=blender_point(pos)
    obj.rotation_euler.y=math.radians(roll)
    group="Body" if owner is None else "Hair" if name.startswith(("Hair","Fringe")) else "Face" if owner=="Head" else "Outfit"
    obj.users_collection[0].objects.unlink(obj)
    groups[group].objects.link(obj)
    obj.data.materials.append(materials[color])
    objects[name]=obj
rig=bpy.data.objects.new("AnimeBaseRig",bpy.data.armatures.new("R6"))
scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active=rig
rig.select_set(True)
bpy.ops.object.mode_set(mode="EDIT")
root=rig.data.edit_bones.new("HumanoidRootPart")
root.head=(0,0,3)
root.tail=(0,.4,3)
for _,parent,child,pivot,_ in joints:
    bone=rig.data.edit_bones.new(child)
    bone.head=blender_point(pivot)
    bone.tail=blender_point(centers[child])+Vector((0,0,.4 if child=="Torso" else 0))
    bone.parent=rig.data.edit_bones[parent]
bpy.ops.object.mode_set(mode="OBJECT")
for name,obj in objects.items():
    obj.parent=rig
    weights=obj.vertex_groups.new(name=pieces[name][3] or name)
    weights.add(list(range(8)),1,"REPLACE")
    obj.modifiers.new("R6","ARMATURE").object=rig
for area in bpy.context.screen.areas:
    if area.type=="VIEW_3D":
        space=area.spaces.active
        space.region_3d.view_location=(0,0,2.5)
        space.region_3d.view_distance=9
        space.region_3d.view_rotation=Vector((-.18,1,-.06)).to_track_quat("-Z","Y")
        space.shading.color_type="MATERIAL"
        space.overlay.show_overlays=False
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/"AnimeBase.blend"))
bpy.ops.export_scene.fbx(filepath=str(OUT/"AnimeBase.fbx"),object_types={"MESH","ARMATURE"},add_leaf_bones=False,bake_anim=False)

# Modelo nativo editable, sin dependencias de mallas o texturas publicadas.
xml=ET.Element("roblox",version="4")
def item(parent,cls,name):
    node=ET.SubElement(parent,"Item",{"class":cls,"referent":"RBX"+name.replace(" ","")})
    props=ET.SubElement(node,"Properties")
    ET.SubElement(props,"string",name="Name").text=name
    return node,props

def prop(p,tag,key,value):
    ET.SubElement(p,tag,name=key).text=str(value)

def vector(p,tag,key,values):
    node=ET.SubElement(p,tag,name=key)
    for axis,num in zip("XYZ",values):
        ET.SubElement(node,axis).text=str(num)
    return node

def frame(p,key,offset,rotation):
    node=vector(p,"CoordinateFrame",key,offset)
    for row in range(3):
        for col in range(3):
            ET.SubElement(node,f"R{row}{col}").text=str(round(rotation[row][col],8))

model,props=item(xml,"Model","AnimeBase")
prop(props,"Ref","PrimaryPart","RBXHumanoidRootPart")
nodes={}
for name,(pos,size,color,owner,roll) in {**pieces,"HumanoidRootPart":((0,3,0),(2,2,1),"Jacket",None,0)}.items():
    nodes[name],p=item(model,"Part",name)
    frame(p,"CFrame",pos,Matrix.Rotation(math.radians(roll),3,"Z"))
    vector(p,"Vector3","size",size)
    prop(p,"Color3uint8","Color3uint8",int("FF"+palette[color],16))
    prop(p,"bool","CanCollide",str(name in ("Head","Torso")).lower())
    prop(p,"bool","Massless",str(owner is not None).lower())
    for surface in ("TopSurface","BottomSurface"):
        prop(p,"token",surface,0)
    if name=="HumanoidRootPart":
        prop(p,"float","Transparency",1)
for name,parent,child,pivot,rotation in joints:
    _,p=item(nodes[parent],"Motor6D",name)
    for i,part in enumerate((parent,child)):
        prop(p,"Ref","Part"+str(i),"RBX"+part.replace(" ",""))
        frame(p,"C"+str(i),Vector(pivot)-centers[part],rotation)
for child,(_,_,_,owner,roll) in pieces.items():
    if owner:
        _,p=item(nodes[child],"Weld",child+"Weld")
        prop(p,"Ref","Part0","RBX"+owner.replace(" ",""))
        prop(p,"Ref","Part1","RBX"+child)
        frame(p,"C0",centers[child]-centers[owner],Matrix.Rotation(math.radians(roll),3,"Z"))
        frame(p,"C1",(0,0,0),Matrix.Identity(3))
humanoid,p=item(model,"Humanoid","Humanoid")
prop(p,"token","RigType",0)
item(humanoid,"Animator","Animator")
ET.indent(xml)
ET.ElementTree(xml).write(OUT/"AnimeBase.rbxmx",encoding="utf-8",xml_declaration=True)

scene.render.engine="BLENDER_WORKBENCH"
scene.display.shading.color_type="MATERIAL"
scene.display.shading.show_shadows=False
scene.display.shading.show_cavity=True
scene.display.shading.cavity_type="WORLD"
bpy.ops.object.camera_add(location=(4,-13,5.1))
cam=bpy.context.object
cam.rotation_euler=(Vector((0,0,2.52))-cam.location).to_track_quat("-Z","Y").to_euler()
cam.data.type="ORTHO"
cam.data.ortho_scale=6.1
scene.camera=cam
scene.render.resolution_x=600
scene.render.resolution_y=680
scene.render.resolution_percentage=100
scene.render.filepath=str(OUT/"AnimeBasePreview.png")
bpy.ops.render.render(write_still=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=str(OUT/"AnimeBase.fbx"))
loaded=next(o for o in bpy.context.scene.objects if o.type=="ARMATURE")
assert set(loaded.data.bones.keys())=={"HumanoidRootPart",*(j[2] for j in joints)}
for _,_,child,_,_ in joints:
    mesh=bpy.data.objects[child]
    assert mesh.find_armature()==loaded
    def vertex():
        evaluated=mesh.evaluated_get(bpy.context.evaluated_depsgraph_get())
        return evaluated.matrix_world @ evaluated.data.vertices[0].co
    before=vertex()
    bone=loaded.pose.bones[child]
    bone.rotation_mode="XYZ"
    bone.rotation_euler.x=.4
    bpy.context.view_layer.update()
    assert (vertex()-before).length>.001,child
    bone.rotation_euler.x=0
    bpy.context.view_layer.update()
print("R6 verificado: seis piezas articuladas.")


