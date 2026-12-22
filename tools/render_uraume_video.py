"""Renderiza el video MP4 showcase de Uraume R15 (3 segmentos, doble ángulo sincronizado):
  1. Giro 360° en pose de reposo (izquierda) + vista 3/4 fija (derecha) — 75 frames (2.50 s)
  2. Walk_Female — Caminata Femenina (2 ciclos de 40f = 80 frames, 2.67 s)
  3. Run_Female  — Carrera Femenina  (3 ciclos de 24f = 72 frames, 2.40 s)

Total: 227 frames a 30 FPS (~7.57 s), 1280×720 H.264 MP4.
No modifica `UraumeR15Motion.blend` (verifica solo lectura).

Uso:
  blender --background --factory-startup --python-exit-code 1 \
    --python tools/render_uraume_video.py -- --spot-check
  blender --background --factory-startup --python-exit-code 1 \
    --python tools/render_uraume_video.py -- --video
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
URAUME_BLEND = ROOT / "art" / "Bosses" / "Uraume" / "R15" / "Motion" / "UraumeR15Motion.blend"
VIDEO_OUT = ROOT / "art" / "Bosses" / "Uraume" / "R15" / "UraumeR15_Showcase.mp4"
SPOT_DIR = Path(
    r"C:\Users\Usuario 1\.gemini\antigravity\brain\eacbb838-19d6-4d93-be8b-9ade6ccece96\scratch\uraume_spot"
)

FPS = 30
TARGET_HEIGHT = 2.0
RIG_HEIGHT = 9.74
SCALE_FACTOR = TARGET_HEIGHT / RIG_HEIGHT

# (id, clip_name, intervals, repeats, start_f, end_f, label_text, spot_frame)
SEGMENTS = [
    ("01_Turntable", None, 75, 1, 1, 75, "1/3  Uraume R15  —  Giro 360° (Reposo)", 18),
    ("02_Walk_Female", "Walk_Female", 40, 2, 76, 155, "2/3  Walk_Female  —  Caminata Femenina", 90),
    ("03_Run_Female", "Run_Female", 24, 3, 156, 227, "3/3  Run_Female  —  Carrera Femenina", 165),
]
TOTAL_FRAMES = 227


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


def set_constant_keys(id_data, data_path: str) -> None:
    """Fuerza interpolación CONSTANT en F-curves coincidentes (Blender 5.x channelbags)."""
    anim = id_data.animation_data
    if not anim or not anim.action:
        return
    act = anim.action
    fcurves = []
    if hasattr(act, "fcurves"):
        fcurves.extend(act.fcurves)
    if hasattr(act, "layers"):
        for layer in act.layers:
            for strip in layer.strips:
                for bag in getattr(strip, "channelbags", []):
                    fcurves.extend(bag.fcurves)
    for fc in fcurves:
        if fc.data_path == data_path:
            for kp in fc.keyframe_points:
                kp.interpolation = "CONSTANT"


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
    set_constant_keys(obj, "hide_render")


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
) -> bpy.types.Object:
    curve = bpy.data.curves.new(name=f"Txt_{name}", type="FONT")
    curve.body = text
    curve.size = size
    curve.align_x = "CENTER"
    curve.align_y = "CENTER"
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


def measure_foot_min_z(meshes: List[bpy.types.Object], stage_empty: bpy.types.Object) -> float:
    """Mide la cota Z mínima evaluada de los pies en espacio de mundo (relativa al stage Z=0)."""
    bpy.context.view_layer.update()
    deps = bpy.context.evaluated_depsgraph_get()
    foot_objs = [m for m in meshes if "Foot" in m.name]
    zs: List[float] = []
    for obj in foot_objs:
        ev = obj.evaluated_get(deps)
        mw = ev.matrix_world
        for v in ev.data.vertices:
            zs.append((mw @ v.co).z - stage_empty.location.z)
    return min(zs) if zs else 0.0


def schedule_nla(
    rig: bpy.types.Object,
    clip_name: str,
    act: bpy.types.Action,
    start_f: int,
    intervals: int,
    repeats: int,
) -> None:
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


def load_uraume_pair() -> Tuple[List[bpy.types.Object], List[bpy.types.Object], List[bpy.types.Object], Dict[str, bpy.types.Action]]:
    sc = bpy.context.scene
    with bpy.data.libraries.load(str(URAUME_BLEND), link=False) as (data_from, data_to):
        data_to.objects = list(data_from.objects)
        data_to.actions = [a for a in data_from.actions if a in ("Walk_Female", "Run_Female")]

    loaded = [o for o in data_to.objects if o is not None]
    rig_lat = next(o for o in loaded if o.type == "ARMATURE")
    rig_lat.name = "Uraume_Lat"
    meshes_lat = [o for o in loaded if o.type == "MESH"]
    actions = {a.name: a for a in data_to.actions if a is not None}

    for o in loaded:
        if o != rig_lat and o not in meshes_lat:
            bpy.data.objects.remove(o, do_unlink=True)

    sc.collection.objects.link(rig_lat)
    for m in meshes_lat:
        sc.collection.objects.link(m)
        m.parent = rig_lat
        for mod in m.modifiers:
            if mod.type == "ARMATURE":
                mod.object = rig_lat

    # Duplicar copia derecha (vista 3/4) compartiendo mallas/texturas con armadura propia.
    rig_t34 = rig_lat.copy()
    rig_t34.name = "Uraume_T34"
    sc.collection.objects.link(rig_t34)
    meshes_t34: List[bpy.types.Object] = []
    for m in meshes_lat:
        mc = m.copy()
        mc.name = f"{m.name}_T34"
        sc.collection.objects.link(mc)
        mc.parent = rig_t34
        for mod in mc.modifiers:
            if mod.type == "ARMATURE":
                mod.object = rig_t34
        meshes_t34.append(mc)

    for rig in (rig_lat, rig_t34):
        rig.animation_data_create()
        rig.animation_data.action = None
        rig.animation_data.use_nla = True
        rig.hide_render = True
        for pb in rig.pose.bones:
            pb.matrix_basis.identity()

    # Crear Empties de escenario (izquierda: giro 360° -> lateral; derecha: vista 3/4).
    stage_lat = bpy.data.objects.new("Stage_Uraume_Lat", None)
    stage_t34 = bpy.data.objects.new("Stage_Uraume_T34", None)
    for st, rig, x_pos, rot_z in (
        (stage_lat, rig_lat, -1.35, 90.0),
        (stage_t34, rig_t34, 1.35, -35.0),
    ):
        sc.collection.objects.link(st)
        st.location = (x_pos, 0.0, 0.0)
        st.rotation_euler = (0.0, 0.0, math.radians(rot_z))
        st.scale = (SCALE_FACTOR, SCALE_FACTOR, SCALE_FACTOR)
        rig.parent = st
        rig.location = (0.0, 0.0, 0.0)
        rig.rotation_euler = (0.0, 0.0, 0.0)
        rig.scale = (1.0, 1.0, 1.0)

    # Programar NLA de Walk_Female y Run_Female en ambos rigs.
    for _sid, clip_name, intervals, repeats, start_f, end_f, _label, _spot in SEGMENTS:
        if clip_name is None:
            continue
        for rig in (rig_lat, rig_t34):
            schedule_nla(rig, clip_name, actions[clip_name], start_f, intervals, repeats)
        print(f"NLA {clip_name}: {start_f}..{end_f} ({repeats}x{intervals}f)", flush=True)

    # Medir contacto exacto del suelo en Reposo (frame 1) vs Walk_Female (frame 76) vs Run_Female (frame 156).
    sample_frames = [(1, 75), (76, 155), (156, 227)]
    sc.frame_set(1)
    z_rest = -measure_foot_min_z(meshes_lat, stage_lat)
    sc.frame_set(76)
    z_walk = -measure_foot_min_z(meshes_lat, stage_lat)
    sc.frame_set(156)
    z_run = -measure_foot_min_z(meshes_lat, stage_lat)
    print(f"GROUNDING Z offsets -> Rest={z_rest:.4f}, Walk={z_walk:.4f}, Run={z_run:.4f}", flush=True)

    for st, x_pos in ((stage_lat, -1.35), (stage_t34, 1.35)):
        for (sf, ef), z_off in zip(sample_frames, (z_rest, z_walk, z_run)):
            st.location = (x_pos, 0.0, z_off)
            st.keyframe_insert("location", index=2, frame=sf)
            st.keyframe_insert("location", index=2, frame=ef)
        set_constant_keys(st, "location")

    # Animar giro 360° suave en la vista izquierda durante el segmento 1 (f=1..75),
    # y fijar perfil lateral mirando hacia el centro (+X => rot_z = +90°) en f=76..227.
    stage_lat.rotation_euler = (0.0, 0.0, 0.0)
    stage_lat.keyframe_insert("rotation_euler", index=2, frame=1)
    stage_lat.rotation_euler = (0.0, 0.0, math.tau)
    stage_lat.keyframe_insert("rotation_euler", index=2, frame=75)
    stage_lat.rotation_euler = (0.0, 0.0, math.radians(90.0))
    stage_lat.keyframe_insert("rotation_euler", index=2, frame=76)
    stage_lat.rotation_euler = (0.0, 0.0, math.radians(90.0))
    stage_lat.keyframe_insert("rotation_euler", index=2, frame=227)

    # Linealidad uniforme para el giro 360° y corte seco en el salto al perfil lateral.
    anim = stage_lat.animation_data
    if anim and anim.action:
        fcurves = []
        if hasattr(anim.action, "fcurves"):
            fcurves.extend(anim.action.fcurves)
        if hasattr(anim.action, "layers"):
            for layer in anim.action.layers:
                for strip in layer.strips:
                    for bag in getattr(strip, "channelbags", []):
                        fcurves.extend(bag.fcurves)
        for fc in fcurves:
            if fc.data_path == "rotation_euler":
                for kp in fc.keyframe_points:
                    kp.interpolation = "LINEAR" if kp.co.x < 75 else "CONSTANT"

    return [stage_lat, stage_t34], [rig_lat, rig_t34], meshes_lat + meshes_t34, actions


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


def setup_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.fps = FPS
    sc.render.fps_base = 1
    sc.frame_start = 1
    sc.frame_end = TOTAL_FRAMES

    load_uraume_pair()

    # Suelo gris oscuro con cuadrícula sutil para evaluar el apoyo exacto de las zori.
    floor_mat = bpy.data.materials.new("StudioFloor")
    floor_mat.use_nodes = True
    floor_mat.diffuse_color = (0.20, 0.21, 0.25, 1.0)
    bpy.ops.mesh.primitive_plane_add(size=18.0, location=(0.0, 0.0, -0.002))
    floor = bpy.context.object
    floor.data.materials.append(floor_mat)

    line_mat = bpy.data.materials.new("GridLine")
    line_mat.use_nodes = True
    line_mat.diffuse_color = (0.40, 0.42, 0.49, 1.0)
    for k in range(-6, 7):
        pos = k * 0.5
        for rot, loc in (((0, 0, 0), (0, pos, 0.001)), ((0, 0, math.pi * 0.5), (pos, 0, 0.001))):
            bpy.ops.mesh.primitive_plane_add(size=1.0, location=loc, rotation=rot)
            bar = bpy.context.object
            bar.scale = (10.0, 0.012, 1.0)
            bar.data.materials.append(line_mat)
            bar.visible_shadow = False

    world = bpy.data.worlds.new("StudioWorld")
    sc.world = world
    world.color = (0.76, 0.78, 0.83)

    # Cámara frontal levemente picada para apreciar ambos ángulos y el apoyo de pies.
    cam_data = bpy.data.cameras.new("ShowcaseCam")
    cam_data.lens = 45.0
    cam_obj = bpy.data.objects.new("ShowcaseCam", cam_data)
    sc.collection.objects.link(cam_obj)
    sc.camera = cam_obj
    cam_obj.location = (0.0, -7.75, 1.78)
    target = Vector((0.0, 0.0, 1.02))
    cam_obj.rotation_euler = (target - cam_obj.location).to_track_quat("-Z", "Y").to_euler()

    # HUD limpio y legible parentado a la cámara.
    banner_mat = make_emissive_mat("HUDBanner", (0.14, 0.09, 0.16, 1.0), strength=1.0)
    pill_mat = make_emissive_mat("HUDPill", (0.14, 0.15, 0.20, 1.0), strength=1.0)
    txt_white = make_emissive_mat("HUDWhite", (0.98, 0.97, 0.98, 1.0), strength=1.0)

    make_cam_plane("TopBanner", cam_obj, (0.0, 0.94, -5.0), (3.62, 0.175), banner_mat)
    make_cam_plane("PillLeft", cam_obj, (-0.98, -0.94, -5.0), (0.96, 0.12), pill_mat)
    make_cam_plane("PillRight", cam_obj, (0.98, -0.94, -5.0), (0.76, 0.12), pill_mat)

    lbl_turn = make_cam_label("LblTurn", "GIRO 360°", cam_obj, (-0.98, -0.94, -4.996), 0.072, txt_white)
    set_visibility_window(lbl_turn, 1, 75)
    lbl_lat = make_cam_label("LblLat", "VISTA LATERAL", cam_obj, (-0.98, -0.94, -4.996), 0.072, txt_white)
    set_visibility_window(lbl_lat, 76, 227)
    make_cam_label("LblT34", "VISTA 3/4", cam_obj, (0.98, -0.94, -4.996), 0.072, txt_white)

    for sid, _clip, _itv, _rep, start_f, end_f, label_text, _spot in SEGMENTS:
        lbl = make_cam_label(f"Seg_{sid}", label_text, cam_obj, (0.0, 0.94, -4.996), 0.088, txt_white)
        set_visibility_window(lbl, start_f, end_f)

    # Render Workbench con texturas, sombra de contacto y contorno sutil estilo anime.
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.render.film_transparent = False
    sc.render.resolution_x = 1280
    sc.render.resolution_y = 720
    sc.render.resolution_percentage = 100
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.exposure = 0.0
    sh = sc.display.shading
    sh.light = "STUDIO"
    sh.studio_light = "paint.sl"
    sh.color_type = "TEXTURE"
    sh.background_type = "WORLD"
    sh.show_shadows = True
    sh.shadow_intensity = 0.36
    sh.show_cavity = False
    sh.show_object_outline = True
    sh.object_outline_color = (0.01, 0.01, 0.02)
    sc.display.render_aa = "8"


def render_spot_check() -> None:
    SPOT_DIR.mkdir(parents=True, exist_ok=True)
    sc = bpy.context.scene
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGB"
    for sid, _clip, _itv, _rep, _sf, _ef, _lbl, spot_f in SEGMENTS:
        sc.frame_set(spot_f)
        out_p = SPOT_DIR / f"spot_{sid}.png"
        sc.render.filepath = str(out_p)
        bpy.ops.render.render(write_still=True)
        print(f"SPOT OK: {out_p} (f={spot_f})", flush=True)


def render_video() -> None:
    VIDEO_OUT.parent.mkdir(parents=True, exist_ok=True)
    sc = bpy.context.scene
    configure_video_ffmpeg(sc, VIDEO_OUT)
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
