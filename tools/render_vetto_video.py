"""Renderiza un video MP4 showcase de los 13 movimientos base de Vetto (Paso 1).

No modifica Vetto_MovimientosBase.blend ni Vetto.blend.
Salida: art/Personajes/Vetto/MovimientosBase/Vetto_MovimientosBase.mp4
"""
from __future__ import annotations

import json
import math
from pathlib import Path

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
OUT_DIR = ROOT / "art" / "Personajes" / "Vetto" / "MovimientosBase"
BLEND_PATH = OUT_DIR / "Vetto_MovimientosBase.blend"
MANIFEST_PATH = OUT_DIR / "MotionManifest.json"
VIDEO_OUT = OUT_DIR / "Vetto_MovimientosBase.mp4"


def set_video_output(sc: bpy.types.Scene, out_path: Path) -> None:
    """Configura salida MP4 H.264 compatible con Blender 5.x."""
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
    curve.size = 0.24
    curve.align_x = "LEFT"
    curve.align_y = "TOP"
    obj = bpy.data.objects.new(name=f"Label_{name}", object_data=curve)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(mat)
    obj.parent = cam_obj
    # Esquina superior izquierda del plano cercano de cámara
    obj.location = (-2.65, 1.42, -5.0)
    obj.rotation_euler = (0.0, 0.0, 0.0)
    obj.visible_shadow = False

    # Ocultar fuera del rango del clip
    obj.hide_render = True
    obj.keyframe_insert("hide_render", frame=0)
    obj.hide_render = False
    obj.keyframe_insert("hide_render", frame=start_f)
    obj.hide_render = True
    obj.keyframe_insert("hide_render", frame=end_f + 1)
    if obj.animation_data and obj.animation_data.action:
        for fc in obj.animation_data.action.fcurves if hasattr(obj.animation_data.action, "fcurves") else []:
            for kp in fc.keyframe_points:
                kp.interpolation = "CONSTANT"
    return obj


def main() -> None:
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    clips = manifest["clips"]
    fps = int(manifest["fps"])

    bpy.ops.wm.open_mainfile(filepath=str(BLEND_PATH))
    sc = bpy.context.scene
    sc.render.fps = fps
    sc.render.fps_base = 1

    rig = bpy.data.objects["Vetto"]
    rig.animation_data_create()
    rig.animation_data.action = None
    rig.animation_data.use_nla = True

    # Cuántas veces repetir cada loop para que se aprecie con calma
    repeats = {
        "Idle_Combat": 1,
        "Walk_Stalk": 2,
        "Run_Predator": 2,
        "Strafe_Left": 2,
        "Strafe_Right": 2,
    }
    hold_after = {
        "Death_Collapse": 15,
    }

    # Suelo oscuro limpio con cuadrícula sutil para percibir el contacto
    floor_mat = bpy.data.materials.new("ArenaFloor")
    floor_mat.use_nodes = True
    bsdf = next(n for n in floor_mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (0.14, 0.15, 0.19, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.78

    bpy.ops.mesh.primitive_plane_add(size=60.0, location=(0.0, 0.0, -0.004))
    floor = bpy.context.object
    floor.data.materials.append(floor_mat)

    line_mat = bpy.data.materials.new("GridLine")
    line_mat.use_nodes = True
    lbsdf = next(n for n in line_mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    lbsdf.inputs["Base Color"].default_value = (0.28, 0.30, 0.38, 1.0)
    lbsdf.inputs["Roughness"].default_value = 0.65

    for k in range(-5, 6):
        pos = k * 3.0
        for rot, loc in (((0, 0, 0), (0, pos, 0.0)), ((0, 0, math.pi / 2), (pos, 0, 0.0))):
            bpy.ops.mesh.primitive_plane_add(size=1.0, location=(loc[0], loc[1], 0.001), rotation=rot)
            bar = bpy.context.object
            bar.scale = (30.0, 0.04, 1.0)
            bar.data.materials.append(line_mat)

    # Fondo suave
    if sc.world is None:
        sc.world = bpy.data.worlds.new("World")
    sc.world.use_nodes = True
    bg = sc.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.10, 0.11, 0.14, 1.0)
        bg.inputs[1].default_value = 1.0

    # Cámara 3/4 clara (encuadre amplio para Dash_Burst, Backstep_Evade y Death_Collapse)
    cam_data = bpy.data.cameras.new("ShowcaseCam")
    cam_data.lens = 42.0
    cam_obj = bpy.data.objects.new("ShowcaseCam", cam_data)
    sc.collection.objects.link(cam_obj)
    sc.camera = cam_obj
    cam_obj.location = (13.5, -20.5, 9.8)
    target = Vector((0.0, 0.0, 4.6))
    cam_obj.rotation_euler = (target - cam_obj.location).to_track_quat("-Z", "Y").to_euler()

    # Iluminación de estudio de 3 puntos
    def add_sun(name: str, energy: float, rot, angle: float = 0.25):
        ld = bpy.data.lights.new(name, "SUN")
        ld.energy = energy
        ld.angle = angle
        lo = bpy.data.objects.new(name, ld)
        sc.collection.objects.link(lo)
        lo.rotation_euler = rot
        return lo

    add_sun("Key", 2.8, (0.85, -0.45, -0.35), 0.2)
    add_sun("Fill", 1.1, (1.15, 0.45, 2.35), 0.55)
    add_sun("Rim", 1.4, (0.75, 0.20, 3.05), 0.35)

    # Material claro para etiquetas de texto (compatible con Workbench y EEVEE)
    txt_mat = bpy.data.materials.new("LabelMat")
    txt_mat.use_nodes = True
    txt_mat.diffuse_color = (1.0, 0.96, 0.82, 1.0)
    nt = txt_mat.node_tree
    nt.nodes.clear()
    out_node = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (1.0, 0.96, 0.85, 1.0)
    em.inputs["Strength"].default_value = 2.0
    nt.links.new(em.outputs[0], out_node.inputs["Surface"])

    # Montar las 13 acciones en NLA + etiquetas por rango
    clip_list = list(clips.items())
    cursor = 1
    track = rig.animation_data.nla_tracks.new()
    track.name = "Showcase"

    for idx, (cname, info) in enumerate(clip_list, start=1):
        act = bpy.data.actions[cname]
        rep = repeats.get(cname, 1)
        extra = hold_after.get(cname, 0)
        strip = track.strips.new(name=cname, start=cursor, action=act)
        if hasattr(strip, "action_slot") and len(act.slots):
            strip.action_slot = act.slots[0]
        strip.repeat = rep
        strip.frame_end = cursor + int(round((info["frames"] - 1) * rep))
        end_f = int(round(strip.frame_end)) + extra
        if extra > 0:
            strip.extrapolation = "HOLD_FORWARD"

        cat_es = {"Locomotion": "Locomocion", "Mobility": "Movilidad", "State": "Estado"}.get(
            info["category"], info["category"]
        )
        label_text = f"{idx}/{len(clip_list)}  {cname}  ({cat_es})"
        make_label(cname, label_text, cam_obj, cursor, end_f, txt_mat)
        print(f"NLA {idx:02d} {cname}: {cursor}..{end_f}", flush=True)
        cursor = end_f + 1

    total_frames = cursor - 1
    sc.frame_start = 1
    sc.frame_end = total_frames
    print(f"TOTAL FRAMES: {total_frames} ({total_frames / fps:.2f} s @ {fps} fps)", flush=True)

    # Colores de viewport para Workbench (piso y líneas)
    floor_mat.diffuse_color = (0.14, 0.15, 0.19, 1.0)
    line_mat.diffuse_color = (0.30, 0.33, 0.42, 1.0)

    # Render con BLENDER_WORKBENCH (ultra rápido, nítido y fiel a colores de material)
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "STUDIO"
    sc.display.shading.color_type = "MATERIAL"
    sc.display.shading.show_shadows = True
    sc.display.shading.shadow_intensity = 0.45
    sc.display.shading.show_cavity = True
    sc.display.shading.show_specular_highlight = True
    sc.render.resolution_x = 960
    sc.render.resolution_y = 540
    sc.render.resolution_percentage = 100
    set_video_output(sc, VIDEO_OUT)

    bpy.ops.render.render(animation=True)
    print(f"VIDEO OK: {VIDEO_OUT} ({VIDEO_OUT.stat().st_size} bytes)", flush=True)


if __name__ == "__main__":
    main()
