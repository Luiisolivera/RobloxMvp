import bpy, json
from mathutils import Matrix
from pathlib import Path
root = Path(r"C:/Users/Usuario 1/Documents/ChatGPT/SALANDO ME")
bpy.ops.wm.open_mainfile(filepath=str(root / "art/Personajes/Vetto/MovimientosBase/Vetto_MovimientosBase.blend"))
rig = bpy.data.objects["Vetto"]
rig.animation_data_create()
sc = bpy.context.scene
S = Matrix.Diagonal((-1.,1.,-1.,1.))
out = {}
for name in ["Idle_Combat","Walk_Stalk","Run_Predator","Strafe_Left","Strafe_Right","Dash_Burst","Backstep_Evade","Hit_PoiseFlinch","Stagger_Knee","Roar_Enrage","Death_Collapse"]:
    act = bpy.data.actions.get(name)
    if not act:
        print("MISSING",name,flush=True)
        continue
    rig.animation_data.action = act
    if len(act.slots): rig.animation_data.action_slot = act.slots[0]
    start, end = map(round, act.frame_range)
    frames = list(range(start,end,3)) + [end]
    poses = []
    for frame in frames:
        sc.frame_set(frame)
        bpy.context.view_layer.update()
        row = {}
        for b in rig.pose.bones:
            m = S @ b.matrix_basis @ S
            row[b.name] = [round(m[i][j],4) for i,j in [(0,3),(1,3),(2,3),(0,0),(0,1),(0,2),(1,0),(1,1),(1,2),(2,0),(2,1),(2,2)]]
        poses.append([round((frame-start)/30,4),row])
    out[name] = poses
    print("EXPORTED",name,len(poses),flush=True)
(root / "tools/vetto_base_samples.json").write_text(json.dumps(out,separators=(",",":")),encoding="utf8")
