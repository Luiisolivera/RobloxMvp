"""Exporta los 3 ataques de Vetto desde Vetto_Ataques.blend en formato calibrado para Roblox.

Convención verificada contra Idle_Combat (rbxassetid://113852841647324) con error < 1e-6:
    S = diag(-1, 1, -1, 1)
    M_roblox = S @ pbone.matrix_basis @ S
"""
from __future__ import annotations

import json
from pathlib import Path

import bpy
from mathutils import Matrix

ROOT = Path(__file__).resolve().parents[1]
ATTACKS_DIR = ROOT / "art" / "Personajes" / "Vetto" / "Ataques"
BLEND_PATH = ATTACKS_DIR / "Vetto_Ataques.blend"
MANIFEST_PATH = ATTACKS_DIR / "AttacksManifest.json"
OUT_JSON = ATTACKS_DIR / "RobloxKeyframes.json"


def main() -> None:
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    fps = int(manifest["fps"])

    bpy.ops.wm.open_mainfile(filepath=str(BLEND_PATH))
    sc = bpy.context.scene
    sc.render.fps = fps
    sc.render.fps_base = 1

    rig = bpy.data.objects["Vetto"]
    rig.animation_data_create()

    parents = {b.name: (b.parent.name if b.parent else None) for b in rig.data.bones}
    bone_names = [b.name for b in rig.data.bones]

    # Matriz de conversión exacta Blender -> Roblox verificada con Idle_Combat y Dash_Burst
    S = Matrix.Diagonal((-1.0, 1.0, -1.0, 1.0))

    result = {
        "character": "Vetto",
        "fps": fps,
        "rootPoseName": "Vetto",
        "boneNames": bone_names,
        "parents": parents,
        "attacks": {},
    }

    for name, info in manifest["attacks"].items():
        act = bpy.data.actions[name]
        rig.animation_data.action = act
        if len(act.slots):
            rig.animation_data.action_slot = act.slots[0]

        frames_count = int(info["frames"])
        events_by_frame: dict[int, list[str]] = {}
        for ev in info["events"]:
            fr = int(ev["frame"])
            events_by_frame.setdefault(fr, []).append(str(ev["name"]))

        keyframes = []
        for f in range(1, frames_count + 1):
            sc.frame_set(f)
            bpy.context.view_layer.update()
            poses = {}
            for bn in bone_names:
                pbone = rig.pose.bones[bn]
                m = S @ pbone.matrix_basis @ S
                vals = [
                    m[0][3], m[1][3], m[2][3],
                    m[0][0], m[0][1], m[0][2],
                    m[1][0], m[1][1], m[1][2],
                    m[2][0], m[2][1], m[2][2],
                ]
                poses[bn] = [round(float(v), 5) for v in vals]

            kf_entry = {
                "frame": f,
                "time": round((f - 1) / float(fps), 5),
                "poses": poses,
            }
            if f in events_by_frame:
                kf_entry["markers"] = events_by_frame[f]
            keyframes.append(kf_entry)

        result["attacks"][name] = {
            "displayName": info["displayName"],
            "description": info["description"],
            "priority": info["priority"],
            "looped": bool(info["looped"]),
            "frames": frames_count,
            "durationSeconds": info["durationSeconds"],
            "events": info["events"],
            "sampleFrame": info["sampleFrame"],
            "keyframes": keyframes,
        }
        if name == "Attack_BeastMagic":
            golpe_frames = [
                ev["frame"] for ev in info["events"] if ev.get("name") == "Golpe"
            ]
            assert 32 in golpe_frames, f"Falta marcador Golpe en cuadro 32: {info['events']}"
        print(f"EXPORTED {name}: {len(keyframes)} keyframes, markers={len(info['events'])}", flush=True)

    OUT_JSON.write_text(json.dumps(result, ensure_ascii=False), encoding="utf-8")
    print(f"SAVED {OUT_JSON} ({OUT_JSON.stat().st_size} bytes)", flush=True)


if __name__ == "__main__":
    main()
