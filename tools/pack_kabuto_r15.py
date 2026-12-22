"""Empaqueta las quince piezas, sus articulaciones y dos ciclos de Motor6D."""
from pathlib import Path
import json
import os
import sys
import subprocess
import tempfile
sys.path.insert(0,str(Path(__file__).resolve().parent))
import pack_r6_gallery as gallery

folder=Path(__file__).resolve().parents[1]/"art/Bosses/Kabuto"
source=folder/"R15/Motion/KabutoR15Motion.blend"


def extract(work, character="Kabuto"):
    import bpy
    if character=="HornedFighter":
        from build_horned_fighter import layout
    elif character=="Choso":
        from build_choso_r15 import layout
    elif character=="Kechizu":
        from build_kechizu_r15 import layout
    elif character=="Eso":
        from build_eso_r15 import layout
    elif character=="Obito":
        from build_obito_r15 import layout
    elif character=="Uraume":
        from build_uraume_r15 import layout
    else:
        from build_kabuto_r15 import layout
    parts=[]
    center,scale=gallery.extract(work,parts,byte_srgb=character in ("Eso","Kechizu","HornedFighter","Choso"))
    rig=bpy.data.objects[character+"R15"]
    names=[obj.name[:-4] for obj,_ in parts]
    assert len(parts)==15 and set(names)==set(layout)
    meta=[]
    for name in names:
        parent,joint,_,_=layout[name]
        if parent=="HumanoidRootNode":
            parent="HumanoidRootPart"
        x,y,z=rig.data.bones[name].head_local
        pivot=([x,z,-y]-center)*scale
        meta.append([name,parent,joint,*[round(float(i),6) for i in pivot]])
    def encode(data):
        return json.dumps(data,separators=(",",":"))
    data={"R15":encode(meta)}
    clips = {
        "Choso":["Walk_Agile","Run_Ninja","PiercingBlood","Supernova"],
        "HornedFighter":["Walk_Stalk","Run_Predator","GroundBreak","ThornClaw"],
        "Kechizu":["Walk_Stalk","Run_Predator","RotBite","RakingClaw"],
        "Eso":["Walk_Stalk","Run_Predator","WingKing"],
        "Uraume":["Walk_Female","Run_Female"],
    }.get(character,["Walk_Agile","Run_Ninja"])
    for clip in clips:
        action=bpy.data.actions[clip]
        rig.animation_data_create()
        rig.animation_data.action=action
        rig.animation_data.action_slot=action.slots[0]
        frames=[]
        for frame in range(1,int(action.frame_range[1])):
            bpy.context.scene.frame_set(frame)
            row=[]
            for name in names:
                bone=rig.pose.bones[name]
                basis=bone.bone.matrix_local.to_quaternion()
                q=basis @ bone.rotation_quaternion @ basis.inverted()
                p=(basis @ bone.location)*scale
                if name=="LowerTorso":
                    p.z-=meta[names.index(name)][4]
                row.append([round(v,6) for v in (-p.x,p.z,p.y,-q.x,q.z,q.y,q.w)])
            frames.append(row)
        data[clip]=encode(frames)
    (work/"parts.json").write_text(encode([[n for _,n in parts],data]))


if __name__=="__main__":
    if "--" in sys.argv:
        extract(Path(sys.argv[-1]),sys.argv[-2])
    else:
        character=sys.argv[1] if len(sys.argv)>1 else "Kabuto"
        assert character in ("Obito","Kabuto","Eso","Kechizu","HornedFighter","Choso","Uraume")
        folder=folder.with_name(character)
        source=folder/f"R15/Motion/{character}R15Motion.blend"
        blender=os.getenv("BLENDER_EXE","C:/Program Files/Blender Foundation/Blender 5.3/blender.exe")
        with tempfile.TemporaryDirectory() as tmp:
            work=Path(tmp)
            subprocess.run([blender,"-b","--factory-startup",str(source),"--python-exit-code","1",
                            "-P",__file__,"--",character,tmp],check=True)
            batches,data=json.loads((work/"parts.json").read_text())
            print("Tris",sum(batches),batches)
            gallery.package(work,folder/(character+".blend"),batches,data)
