"""Renderiza un video MP4 showcase de los 3 ataques firma de Vetto (Paso 2).

Usa Workbench para un render rápido y limpio con sombras y etiquetas en pantalla.
Salida: art/Personajes/Vetto/Ataques/Vetto_Ataques.mp4
"""
from __future__ import annotations

import json
import math
from pathlib import Path

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
OUT_DIR = ROOT / "art" / "Personajes" / "Vetto" / "Ataques"
BLEND_PATH = OUT_DIR / "Vetto_Ataques.blend"
MANIFEST_PATH = OUT_DIR / "AttacksManifest.json"
VIDEO_OUT = OUT_DIR / "Vetto_Ataques.mp4"


def set_video_output(sc: bpy.types.Scene, out_path: Path) -> None:
    img = sc.render.image_settings
    if hasattr(img, "media_type"):
        img.media_type = "VIDEO"
    img.file_format = "FFMPEG"
    sc.render.ffmpeg.format = "MPEG4"
    sc.render.ffmpeg.codec = "H264"
    sc.render.ffmpeg.constant_rate_factor = "MEDIUM"
    sc.render.ffmpeg.ffmpeg_preset = "GOOD"
    sc.render.ffmpeg.audio_codec = "NONE"
    sc.render.filepath = str(out_path)


def make_label(name: str, text: str, cam_obj: bpy.types.Object, start_f: int, end_f: int, mat: bpy.types.Material) -> bpy.types.Object:
    curve = bpy.data.curves.new(name=f"Txt_{name}", type="FONT")
    curve.body = text
    curve.size = 0.22
    curve.align_x = "LEFT"
    curve.align_y = "TOP"
    obj = bpy.data.objects.new(name=f"Label_{name}", object_data=curve)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(mat)
    obj.parent = cam_obj
    obj.location = (-2.65, 1.42, -5.0)
    obj.rotation_euler = (0.0, 0.0, 0.0)
    obj.visible_shadow = False

    obj.hide_render = True
    obj.keyframe_insert("hide_render", frame=0)
    obj.hide_render = False
    obj.keyframe_insert("hide_render", frame=start_f)
    obj.hide_render = True
    obj.keyframe_insert("hide_render", frame=end_f + 1)
    return obj


def main() -> None:
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    attacks = manifest["attacks"]
    fps = int(manifest["fps"])

    bpy.ops.wm.open_mainfile(filepath=str(BLEND_PATH))
    sc = bpy.context.scene
    sc.render.fps = fps
    sc.render.fps_base = 1

    rig = bpy.data.objects["Vetto"]
    rig.animation_data_create()
    rig.animation_data.action = None
    rig.animation_data.use_nla = True

    floor_mat = bpy.data.materials.new("ArenaFloor")
    floor_mat.diffuse_color = (0.14, 0.15, 0.19, 1.0)
    bpy.ops.mesh.primitive_plane_add(size=60.0, location=(0.0, 0.0, -0.004))
    floor = bpy.context.object
    floor.data.materials.append(floor_mat)

    line_mat = bpy.data.materials.new("GridLine")
    line_mat.diffuse_color = (0.30, 0.32, 0.42, 1.0)
    for k in range(-5, 6):
        pos = k * 3.0
        for rot, loc in (((0, 0, 0), (0, pos, 0.0)), ((0, 0, math.pi / 2), (pos, 0, 0.0))):
            bpy.ops.mesh.primitive_plane_add(size=1.0, location=(loc[0], loc[1], 0.001), rotation=rot)
            bar = bpy.context.object
            bar.scale = (30.0, 0.04, 1.0)
            bar.data.materials.append(line_mat)

    if sc.world is None:
        sc.world = bpy.data.worlds.new("World")
    sc.world.color = (0.09, 0.10, 0.13)

    cam_data = bpy.data.cameras.new("ShowcaseCam")
    cam_data.lens = 42.0
    cam_obj = bpy.data.objects.new("ShowcaseCam", cam_data)
    sc.collection.objects.link(cam_obj)
    sc.camera = cam_obj
    cam_obj.location = (13.0, -19.5, 9.2)
    target = Vector((0.0, 0.0, 4.6))
    cam_obj.rotation_euler = (target - cam_obj.location).to_track_quat("-Z", "Y").to_euler()

    txt_mat = bpy.data.materials.new("LabelMat")
    txt_mat.diffuse_color = (1.0, 0.96, 0.82, 1.0)

    cursor = 1
    pause = 10
    for idx, (name, info) in enumerate(attacks.items(), start=1):
        act = bpy.data.actions[name]
        track = rig.animation_data.nla_tracks.new()
        track.name = name
        dur = int(info["frames"])
        strip = track.strips.new(name, cursor, act)
        strip.action_frame_start = 1
        strip.action_frame_end = dur
        strip.blend_type = "REPLACE"
        strip.extrapolation = "HOLD" if idx == len(attacks) else "NOTHING"
        make_label(name, f"{idx}/3  {info['displayName']} ({name})", cam_obj, cursor, cursor + dur + pause - 1, txt_mat)
        cursor += dur + pause

    sc.frame_start = 1
    sc.frame_end = cursor - 1

    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "STUDIO"
    sc.display.shading.color_type = "MATERIAL"
    sc.display.shading.show_shadows = True
    sc.display.shading.show_cavity = True
    sc.render.resolution_x = 960
    sc.render.resolution_y = 540
    sc.render.resolution_percentage = 100
    set_video_output(sc, VIDEO_OUT)

    print(f"RENDER {VIDEO_OUT} frames=1..{sc.frame_end} ({sc.frame_end / fps:.1f}s)", flush=True)
    bpy.ops.render.render(animation=True)
    print(f"OK VIDEO {VIDEO_OUT}", flush=True)


if __name__ == "__main__":
    main()
