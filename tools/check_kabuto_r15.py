"""Comprueba los archivos exportados y renderiza las poses reales para inspección."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from build_kabuto_r15 import bpy,layout,out,Vector,pi,sin,cos,bmesh
character="Kabuto"
if "--" in sys.argv and sys.argv[-1]=="Obito":
    from build_obito_r15 import layout,out
    character="Obito"


def verify(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if path.suffix==".blend":
        bpy.ops.wm.open_mainfile(filepath=str(path))
    elif path.suffix==".fbx":
        bpy.ops.import_scene.fbx(filepath=str(path),use_anim=True,anim_offset=0)
    else:
        bpy.ops.import_scene.gltf(filepath=str(path),disable_bone_shape=True)
    sc=bpy.context.scene
    rig,=[o for o in sc.objects if o.type=="ARMATURE"]
    parts=[o for o in sc.objects if o.type=="MESH"]
    assert {o.name for o in parts}=={n+"_Geo" for n in layout}
    assert len(rig.data.bones)==17
    for obj in parts:
        name=obj.name[:-4]
        assert rig.data.bones[name].parent.name==layout[name][0]
        assert obj.find_armature()==rig
        assert obj.data.uv_layers.active
        assert all(0<=v<=1 for uv in obj.data.uv_layers.active.data for v in uv.uv)
        for vertex in obj.data.vertices:
            group,=[g for g in vertex.groups if g.weight>.00001]
            assert group.weight>.999 and obj.vertex_groups[group.group].name==name
        assert any(n.type=="TEX_IMAGE" and n.image and tuple(n.image.size)==(1024,1024)
                   for m in obj.data.materials for n in m.node_tree.nodes)
        if path.suffix==".blend":
            bm=bmesh.new()
            bm.from_mesh(obj.data)
            if any(not e.is_manifold for e in bm.edges):
                print("Bordes",name,sum(not e.is_manifold for e in bm.edges))
            bm.free()
    if path.parent.name=="Animaciones":
        assert round(rig.animation_data.action.frame_range[1]-rig.animation_data.action.frame_range[0])==(24 if path.stem=="Run_Ninja" else 40)
    print("OK",path.name,len(parts),sum(len(o.data.loop_triangles) for o in parts),flush=True)
    return sc,rig


def review():
    sc,rig=verify(out/f"Motion/{character}R15Motion.blend")
    cam=bpy.data.cameras.new("Review")
    camera=bpy.data.objects.new("Review",cam)
    sc.collection.objects.link(camera)
    sc.camera=camera
    cam.type="ORTHO"
    sc.world=bpy.data.worlds.new("Studio")
    sc.world.color=(.804,.831,.88)
    sc.display.shading.background_type="WORLD"
    sc.display.shading.studio_light="paint.sl"
    sc.display.shading.show_cavity=False
    sc.display.render_aa="8"
    sc.render.resolution_percentage=100
    sc.render.image_settings.file_format="PNG"
    sc.render.image_settings.color_mode="RGB"
    views=[("Front",0,2.34,13),("ThreeQuarter",-.53,2.34,13),("Back",pi,2.34,13),
           ("Walk_Agile",.64,5.87,13.5),("Run_Ninja",.93,5.4,15)]
    if character=="Obito":
        views=[("Front",0,1.25,10.25),("ThreeQuarter",-.53,1.25,10.5),("Back",pi,1.25,10.25),
               ("Profile",pi/2,1.25,10.25),("Walk_Agile",.64,4.58,12.25),("Run_Ninja",1.14,4.1,13.8)]
    for name,a,h,w in views:
        if name in bpy.data.actions:
            act=bpy.data.actions[name]
            rig.animation_data_create()
            rig.animation_data.action=act
            rig.animation_data.action_slot=act.slots[0]
            sc.frame_set(10 if name=="Run_Ninja" else 5)
        axis=Vector((sin(a),-cos(a),.03))
        camera.location=axis*23+Vector((0,-1.8 if name=="Run_Ninja" else 0,h))
        camera.rotation_euler=(-axis).to_track_quat("-Z","Y").to_euler()
        sc.render.resolution_x=720 if w<=13 else 850
        sc.render.resolution_y=936 if w<=13 else 850
        cam.ortho_scale=w
        sc.render.filepath=str(out/(name+".png"))
        bpy.ops.render.render(write_still=True)


for path in [f"{character}R15.blend",f"{character}R15.fbx",f"{character}R15.glb","Motion/Animaciones/Walk_Agile.fbx","Motion/Animaciones/Run_Ninja.fbx"]:
    verify(out/path)
review()
