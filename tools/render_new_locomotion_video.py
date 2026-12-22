"""Renderiza el video MP4 showcase (Paso 3) con los 4 nuevos movimientos:
  1. Walk_Female (Fana, 3 ciclos)
  2. Run_Female  (Fana, 4 ciclos)
  3. Walk_Agile  (Madara, 3 ciclos)
  4. Run_Ninja   (Madara, 4 ciclos — carrera ninja estilo Naruto)

Doble ángulo sincronizado: Vista Lateral (izquierda) + Vista 3/4 (derecha).
No modifica ningún archivo `.blend` de entrada.

Uso:
  blender --background --factory-startup --python-exit-code 1 \
    --python tools/render_new_locomotion_video.py -- --spot-check
  blender --background --factory-startup --python-exit-code 1 \
    --python tools/render_new_locomotion_video.py -- --video
"""
from __future__ import annotations

import argparse
import math
import sys
from pathlib import Path
from typing import Dict, List, Tuple

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
FANA_BLEND = ROOT / "art" / "Bosses" / "Fana" / "MovimientosFemeninos" / "Fana_MovimientosFemeninos.blend"
MADARA_BLEND = ROOT / "art" / "Bosses" / "Madara" / "MovimientosAgiles" / "Madara_MovimientosAgiles.blend"
MADARA_ALBEDO = ROOT / "art" / "Bosses" / "Madara" / "Madara_Albedo.png"

OUT_DIR = ROOT / "art" / "Gallery" / "MotionReferences"
SPOT_DIR = OUT_DIR / "SpotCheck"
VIDEO_OUT = OUT_DIR / "Showcase_NuevosMovimientos.mp4"

FPS = 30
TARGET_HEIGHT = 2.0

# (id, actor, clip_name, intervals, repeats, start_f, end_f, label_text, spot_frame)
SEGMENTS = [
    ("01_Walk_Female", "Fana", "Walk_Female", 40, 3, 1, 120, "1/4  Walk_Female  —  Caminata Femenina (Fana)", 11),
    ("02_Run_Female", "Fana", "Run_Female", 24, 4, 121, 216, "2/4  Run_Female  —  Carrera Femenina (Fana)", 130),
    ("03_Walk_Agile", "Madara", "Walk_Agile", 40, 3, 217, 336, "3/4  Walk_Agile  —  Caminata Ágil Varón (Madara)", 227),
    ("04_Run_Ninja", "Madara", "Run_Ninja", 24, 4, 337, 432, "4/4  Run_Ninja  —  Carrera Ninja Naruto (Madara)", 346),
]
TOTAL_FRAMES = 432


def parse_args() -> argparse.Namespace:
    argv = sys.argv
    argv = argv[argv.index("--") + 1 :] if "--" in argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument("--spot-check", action="store_true")
    parser.add_argument("--video", action="store_true")
    args = parser.parse_args(argv)
    if not args.spot_check and not args.video:
        args.video = True
    return args


def set_visibility_window(obj: bpy.types.Object, start_f: int, end_f: int) -> None:
    """Visibilidad exacta en [start_f, end_f] usando keyframes booleanos."""
    obj.hide_render = True
    obj.keyframe_insert("hide_render", frame=0)
    if start_f > 1:
        obj.hide_render = True
        obj.keyframe_insert("hide_render", frame=start_f - 1)
    obj.hide_render = False
    obj.keyframe_insert("hide_render", frame=start_f)
    obj.hide_render = False
    obj.keyframe_insert("hide_render", frame=end_f)
    if end_f < TOTAL_FRAMES:
        obj.hide_render = True
        obj.keyframe_insert("hide_render", frame=end_f + 1)


def make_emissive_mat(name: str, rgba: Tuple[float, float, float, float], strength: float = 1.0) -> bpy.types.Material:
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.diffuse_color = rgba
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = rgba
    em.inputs["Strength"].default_value = strength
    nt.links.new(em.outputs[0], out.inputs["Surface"])
    return mat


def make_cam_label(
    name: str,
    text: str,
    cam_obj: bpy.types.Object,
    local_loc: Tuple[float, float, float],
    size: float,
    mat: bpy.types.Material,
    align_x: str = "CENTER",
    align_y: str = "CENTER",
) -> bpy.types.Object:
    curve = bpy.data.curves.new(name=f"Txt_{name}", type="FONT")
    curve.body = text
    curve.size = size
    curve.align_x = align_x
    curve.align_y = align_y
    obj = bpy.data.objects.new(name=f"HUD_{name}", object_data=curve)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(mat)
    obj.parent = cam_obj
    obj.location = local_loc
    obj.rotation_euler = (0.0, 0.0, 0.0)
    obj.visible_shadow = False
    return obj


def make_cam_plane(
    name: str,
    cam_obj: bpy.types.Object,
    local_loc: Tuple[float, float, float],
    scale_xy: Tuple[float, float],
    mat: bpy.types.Material,
) -> bpy.types.Object:
    bpy.ops.mesh.primitive_plane_add(size=1.0)
    obj = bpy.context.object
    obj.name = f"HUD_{name}"
    obj.data.materials.append(mat)
    obj.parent = cam_obj
    obj.location = local_loc
    obj.rotation_euler = (0.0, 0.0, 0.0)
    obj.scale = (scale_xy[0], scale_xy[1], 1.0)
    obj.visible_shadow = False
    return obj


def add_area_light(
    name: str,
    location: Tuple[float, float, float],
    target: Tuple[float, float, float],
    energy: float,
    size: float,
    color=(1.0, 1.0, 1.0),
) -> bpy.types.Object:
    ld = bpy.data.lights.new(name=name, type="AREA")
    ld.energy = energy
    ld.size = size
    ld.color = color
    lo = bpy.data.objects.new(name, ld)
    bpy.context.scene.collection.objects.link(lo)
    lo.location = Vector(location)
    lo.rotation_euler = (Vector(target) - lo.location).to_track_quat("-Z", "Y").to_euler()
    return lo


def load_actor(
    blend_path: Path,
    rig_name: str,
    clip_names: List[str],
    scale_factor: float,
    vis_range: Tuple[int, int],
) -> Tuple[List[bpy.types.Object], List[bpy.types.Object], Dict[str, bpy.types.Action]]:
    """Carga rig, mallas y acciones, y crea par (Lateral, 3/4) escalado a TARGET_HEIGHT."""
    sc = bpy.context.scene
    with bpy.data.libraries.load(str(blend_path), link=False) as (data_from, data_to):
        data_to.objects = list(data_from.objects)
        data_to.actions = [a for a in data_from.actions if a in clip_names]

    loaded_objs = [o for o in data_to.objects if o is not None]
    rig_src = next(o for o in loaded_objs if o.type == "ARMATURE" and o.name.startswith(rig_name))
    meshes_src = [o for o in loaded_objs if o.type == "MESH"]
    actions = {a.name: a for a in data_to.actions if a is not None}

    # Limpiar objetos no deseados (luces/cámaras que vinieran en el .blend)
    for o in loaded_objs:
        if o != rig_src and o not in meshes_src:
            bpy.data.objects.remove(o, do_unlink=True)

    # Vincular copia Lateral
    sc.collection.objects.link(rig_src)
    for m in meshes_src:
        sc.collection.objects.link(m)
        m.parent = rig_src
        for mod in m.modifiers:
            if mod.type == "ARMATURE":
                mod.object = rig_src

    # Duplicar copia 3/4 compartiendo mallas/materiales y armadura independiente
    rig_t34 = rig_src.copy()
    rig_t34.name = f"{rig_name}_T34"
    sc.collection.objects.link(rig_t34)
    meshes_t34: List[bpy.types.Object] = []
    for m in meshes_src:
        mc = m.copy()
        mc.name = f"{m.name}_T34"
        sc.collection.objects.link(mc)
        mc.parent = rig_t34
        for mod in mc.modifiers:
            if mod.type == "ARMATURE":
                mod.object = rig_t34
        meshes_t34.append(mc)

    # Asegurar animation_data NLA independiente en ambos rigs
    for rig in (rig_src, rig_t34):
        rig.animation_data_create()
        rig.animation_data.action = None
        rig.animation_data.use_nla = True
        rig.hide_render = True

    # Parentar cada copia a su Empty normalizado (Lateral izquierda, 3/4 derecha)
    placements = [
        (f"Stage_{rig_name}_Lat", rig_src, (-1.42, 0.0, 0.0), 90.0, meshes_src),
        (f"Stage_{rig_name}_T34", rig_t34, (1.42, 0.0, 0.0), 38.0, meshes_t34),
    ]
    for stage_name, rig, loc, rot_z, mlist in placements:
        empty = bpy.data.objects.new(stage_name, None)
        sc.collection.objects.link(empty)
        empty.location = loc
        empty.rotation_euler = (0.0, 0.0, math.radians(rot_z))
        empty.scale = (scale_factor, scale_factor, scale_factor)
        rig.parent = empty
        rig.location = (0.0, 0.0, 0.0)
        rig.rotation_euler = (0.0, 0.0, 0.0)
        rig.scale = (1.0, 1.0, 1.0)
        for m in mlist:
            set_visibility_window(m, vis_range[0], vis_range[1])

    return [rig_src, rig_t34], meshes_src + meshes_t34, actions


def schedule_nla(rig: bpy.types.Object, clip_name: str, act: bpy.types.Action, start_f: int, intervals: int, repeats: int) -> None:
    track = rig.animation_data.nla_tracks.new()
    track.name = clip_name
    strip = track.strips.new(name=clip_name, start=start_f, action=act)
    if hasattr(strip, "action_slot") and len(act.slots):
        strip.action_slot = act.slots[0]
    strip.action_frame_start = 1
    strip.action_frame_end = intervals + 1
    strip.repeat = repeats
    strip.frame_end = start_f + intervals * repeats
    strip.extrapolation = "NOTHING"


def ensure_madara_texture() -> None:
    mat = bpy.data.materials.get("Madara | Sumi")
    if mat and mat.node_tree and MADARA_ALBEDO.exists():
        tex_node = next((n for n in mat.node_tree.nodes if n.type == "TEX_IMAGE"), None)
        if tex_node:
            im = bpy.data.images.load(str(MADARA_ALBEDO), check_existing=True)
            im.colorspace_settings.name = "sRGB"
            if not im.packed_file:
                im.pack()
            tex_node.image = im


def configure_video_ffmpeg(sc: bpy.types.Scene, out_path: Path) -> None:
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


def sync_diffuse_from_bsdf() -> None:
    """Fallback si Workbench fuera necesario: copia Base Color al diffuse_color."""
    for mat in bpy.data.materials:
        if not mat.node_tree:
            continue
        bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if bsdf and not bsdf.inputs["Base Color"].is_linked:
            mat.diffuse_color = tuple(bsdf.inputs["Base Color"].default_value)


def setup_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.fps = FPS
    sc.render.fps_base = 1
    sc.frame_start = 1
    sc.frame_end = TOTAL_FRAMES

    # Cargar Fana (altura 1.68 m -> 2.0 u) y Madara (altura 10.0 u -> 2.0 u)
    fana_rigs, _fana_meshes, fana_acts = load_actor(
        FANA_BLEND, "Fana", ["Walk_Female", "Run_Female"], TARGET_HEIGHT / 1.68, (1, 216)
    )
    madara_rigs, _madara_meshes, madara_acts = load_actor(
        MADARA_BLEND, "Madara", ["Walk_Agile", "Run_Ninja"], TARGET_HEIGHT / 10.0, (217, 432)
    )
    ensure_madara_texture()

    # Programar los 4 segmentos en NLA
    actor_map = {
        "Fana": (fana_rigs, fana_acts),
        "Madara": (madara_rigs, madara_acts),
    }
    for _sid, actor, clip_name, intervals, repeats, start_f, end_f, _label, _spot in SEGMENTS:
        rigs, acts = actor_map[actor]
        for rig in rigs:
            schedule_nla(rig, clip_name, acts[clip_name], start_f, intervals, repeats)
        print(f"NLA {clip_name} ({actor}): {start_f}..{end_f} ({repeats}x{intervals}f)", flush=True)

    # Suelo de estudio con cuadrícula fina para leer contacto de pies y despegue aéreo
    floor_mat = bpy.data.materials.new("StudioFloor")
    floor_mat.use_nodes = True
    floor_mat.diffuse_color = (0.19, 0.20, 0.24, 1.0)
    bsdf = next(n for n in floor_mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (0.19, 0.20, 0.24, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.78

    bpy.ops.mesh.primitive_plane_add(size=18.0, location=(0.0, 0.0, -0.002))
    floor = bpy.context.object
    floor.data.materials.append(floor_mat)

    line_mat = bpy.data.materials.new("GridLine")
    line_mat.use_nodes = True
    line_mat.diffuse_color = (0.39, 0.41, 0.47, 1.0)
    lbsdf = next(n for n in line_mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    lbsdf.inputs["Base Color"].default_value = (0.39, 0.41, 0.47, 1.0)
    lbsdf.inputs["Roughness"].default_value = 0.65

    for k in range(-6, 7):
        pos = k * 0.5
        for rot, loc in (((0, 0, 0), (0, pos, 0.001)), ((0, 0, math.pi * 0.5), (pos, 0, 0.001))):
            bpy.ops.mesh.primitive_plane_add(size=1.0, location=loc, rotation=rot)
            bar = bpy.context.object
            bar.scale = (10.0, 0.012, 1.0)
            bar.data.materials.append(line_mat)
            bar.visible_shadow = False

    # Fondo de estudio gris neutro claro (alto contraste para Fana y Madara)
    world = bpy.data.worlds.new("StudioWorld")
    sc.world = world
    world.color = (0.58, 0.59, 0.62)
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.58, 0.59, 0.62, 1.0)
        bg.inputs[1].default_value = 1.0

    # Iluminación de estudio de 3 puntos
    add_area_light("KeyLight", (3.2, -4.6, 3.6), (0.0, 0.0, 1.0), energy=150.0, size=3.2, color=(1.0, 0.98, 0.95))
    add_area_light("FillLight", (-3.8, -4.2, 2.2), (0.0, 0.0, 1.0), energy=95.0, size=4.0, color=(0.91, 0.95, 1.0))
    add_area_light("RimLight", (0.0, 4.4, 3.2), (0.0, 0.0, 1.0), energy=125.0, size=5.0, color=(1.0, 0.97, 0.95))

    # Cámara principal frontal-ligeramente picada con margen amplio para HUD y salto aéreo
    cam_data = bpy.data.cameras.new("ShowcaseCam")
    cam_data.lens = 45.0
    cam_obj = bpy.data.objects.new("ShowcaseCam", cam_data)
    sc.collection.objects.link(cam_obj)
    sc.camera = cam_obj
    cam_obj.location = (0.0, -7.85, 1.72)
    target = Vector((0.0, 0.0, 1.00))
    cam_obj.rotation_euler = (target - cam_obj.location).to_track_quat("-Z", "Y").to_euler()

    # HUD limpio parentado a cámara
    banner_mat = make_emissive_mat("HUDBanner", (0.16, 0.09, 0.12, 1.0), strength=1.0)
    txt_white = make_emissive_mat("HUDWhite", (0.98, 0.97, 0.95, 1.0), strength=1.0)
    pill_mat = make_emissive_mat("HUDPill", (0.14, 0.15, 0.19, 1.0), strength=1.0)

    make_cam_plane("TopBanner", cam_obj, (0.0, 0.94, -5.0), (3.62, 0.175), banner_mat)
    make_cam_plane("PillLat", cam_obj, (-1.01, -0.94, -5.0), (0.94, 0.12), pill_mat)
    make_cam_plane("PillT34", cam_obj, (1.01, -0.94, -5.0), (0.76, 0.12), pill_mat)
    make_cam_label("LblLat", "VISTA LATERAL", cam_obj, (-1.01, -0.94, -4.996), 0.072, txt_white)
    make_cam_label("LblT34", "VISTA 3/4", cam_obj, (1.01, -0.94, -4.996), 0.072, txt_white)

    for sid, _actor, _clip, _itv, _rep, start_f, end_f, label_text, _spot in SEGMENTS:
        lbl = make_cam_label(f"Seg_{sid}", label_text, cam_obj, (0.0, 0.94, -4.996), 0.088, txt_white)
        set_visibility_window(lbl, start_f, end_f)

    # Configuración render (Workbench con texturas + sombras: ultra rápido y fiel en 1280x720)
    sc.render.film_transparent = False
    sc.render.resolution_x = 1280
    sc.render.resolution_y = 720
    sc.render.resolution_percentage = 100
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.exposure = 0.0

    sync_diffuse_from_bsdf()
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "STUDIO"
    sc.display.shading.color_type = "TEXTURE"
    sc.display.shading.background_type = "WORLD"
    sc.display.shading.show_shadows = True
    sc.display.shading.shadow_intensity = 0.38
    sc.display.shading.show_cavity = True
    sc.display.shading.show_specular_highlight = True


def render_spot_check() -> None:
    SPOT_DIR.mkdir(parents=True, exist_ok=True)
    sc = bpy.context.scene
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGB"

    try:
        for sid, _actor, _clip, _itv, _rep, _sf, _ef, _lbl, spot_f in SEGMENTS:
            sc.frame_set(spot_f)
            out_p = SPOT_DIR / f"spot_{sid}.png"
            sc.render.filepath = str(out_p)
            bpy.ops.render.render(write_still=True)
            print(f"SPOT OK: {out_p} (f={spot_f})", flush=True)
    except Exception as exc:
        print(f"EEVEE fallo ({exc}), usando fallback WORKBENCH...", flush=True)
        sync_diffuse_from_bsdf()
        sc.render.engine = "BLENDER_WORKBENCH"
        sc.display.shading.light = "STUDIO"
        sc.display.shading.color_type = "TEXTURE"
        sc.display.shading.show_shadows = True
        sc.display.shading.shadow_intensity = 0.40
        sc.display.shading.show_cavity = True
        for sid, _actor, _clip, _itv, _rep, _sf, _ef, _lbl, spot_f in SEGMENTS:
            sc.frame_set(spot_f)
            out_p = SPOT_DIR / f"spot_{sid}.png"
            sc.render.filepath = str(out_p)
            bpy.ops.render.render(write_still=True)
            print(f"SPOT WB OK: {out_p} (f={spot_f})", flush=True)


def render_video() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    sc = bpy.context.scene
    configure_video_ffmpeg(sc, VIDEO_OUT)
    try:
        bpy.ops.render.render(animation=True)
    except Exception as exc:
        print(f"EEVEE video fallo ({exc}), usando fallback WORKBENCH...", flush=True)
        sync_diffuse_from_bsdf()
        sc.render.engine = "BLENDER_WORKBENCH"
        sc.display.shading.light = "STUDIO"
        sc.display.shading.color_type = "TEXTURE"
        sc.display.shading.show_shadows = True
        sc.display.shading.shadow_intensity = 0.40
        sc.display.shading.show_cavity = True
        bpy.ops.render.render(animation=True)
    print(f"VIDEO OK: {VIDEO_OUT} ({VIDEO_OUT.stat().st_size} bytes)", flush=True)


def main() -> None:
    args = parse_args()
    setup_scene()
    if args.spot_check:
        render_spot_check()
    if args.video:
        render_video()


if __name__ == "__main__":
    main()
