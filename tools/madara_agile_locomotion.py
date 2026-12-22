"""Generador y render de blocking (Paso 2) para locomoción masculina ágil en Madara.

Aplica `Walk_Agile` (41f) y `Run_Ninja` (25f, carrera ninja estilo Naruto) de
`tools/miniboss_base_motion.py` sobre el rig de 17 huesos de `art/Bosses/Madara/Madara.blend`
sin modificar el archivo original.

Uso:
  blender --background --factory-startup --python-exit-code 1 \
    --python tools/madara_agile_locomotion.py -- --stage blocking
"""
from __future__ import annotations

import argparse
import hashlib
import math
import sys
from pathlib import Path
from typing import Dict, List, Tuple

import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[1]
TOOLS_DIR = Path(__file__).resolve().parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

from miniboss_base_motion import (  # noqa: E402
    AGILE_MALE_CLIP_SPECS,
    FPS,
    build_sampler,
    map_pose_to_rig,
)

BASE_DIR = ROOT / "art" / "Bosses" / "Madara"
SRC_BLEND = BASE_DIR / "Madara.blend"
ALBEDO_PNG = BASE_DIR / "Madara_Albedo.png"
OUT_DIR = BASE_DIR / "MovimientosAgiles"
PREVIEW_DIR = OUT_DIR / "Previews"
BLEND_OUT = OUT_DIR / "Madara_MovimientosAgiles.blend"

EXPECTED_SHA256 = "4f4b3994b5be206b2ec40a0c24edcc12c07c69f31f9fc682cb17008bc30d4a19"
PROFILE_NAME = "shinobi_agile"
FOOT_MESH_NAMES = {"Shinobi | L", "Shinobi | R", "Sarashi | L", "Sarashi | R"}
MANTLE_MESH_NAMES = {"War mantle | L", "War mantle | R"}


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def clamp01(v: float) -> float:
    return min(1.0, max(0.0, v))


def parse_args() -> argparse.Namespace:
    argv = sys.argv
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    else:
        argv = []
    parser = argparse.ArgumentParser()
    parser.add_argument("--stage", choices=("blocking",), default="blocking")
    parser.add_argument("--samples", type=int, default=16)
    return parser.parse_args(argv)


def build_weighted_cloud(
    pieces: List[bpy.types.Object],
    bone_names: List[str],
    name_filter: set[str] | None = None,
) -> Tuple[np.ndarray, Dict[str, Tuple[np.ndarray, np.ndarray]]]:
    cloud_list: List[Tuple[float, float, float, float]] = []
    by_bone: Dict[str, List[Tuple[int, float]]] = {k: [] for k in bone_names}
    for o in pieces:
        if name_filter is not None and o.name not in name_filter:
            continue
        vg_names = {g.index: g.name for g in o.vertex_groups}
        for v in o.data.vertices:
            vi = len(cloud_list)
            for g in v.groups:
                bname = vg_names.get(g.group)
                if bname in by_bone:
                    by_bone[bname].append((vi, g.weight))
            co = o.matrix_world @ v.co
            cloud_list.append((co.x, co.y, co.z, 1.0))

    cloud = np.array(cloud_list, dtype=np.float64)
    weighted: Dict[str, Tuple[np.ndarray, np.ndarray]] = {}
    for bname, entries in by_bone.items():
        if not entries:
            continue
        arr = np.array(entries, dtype=np.float64)
        idx = arr[:, 0].astype(np.int64)
        w = arr[:, 1:2]
        weighted[bname] = (idx, cloud[idx] * w)
    return cloud, weighted


def eval_min_z(
    bones,
    tree: Dict[str, str | None],
    rot_map: Dict[str, object],
    cloud: np.ndarray,
    weighted: Dict[str, Tuple[np.ndarray, np.ndarray]],
) -> float:
    world_m: Dict[str, Matrix] = {}
    z_acc = np.zeros(len(cloud), dtype=np.float64)
    for b in bones:
        bn = b.name
        pivot = b.head_local
        rq = rot_map.get(bn)
        if rq is None:
            local_m = Matrix.Identity(4)
        else:
            local_m = (
                Matrix.Translation(pivot)
                @ rq.to_matrix().to_4x4()
                @ Matrix.Translation(-pivot)
            )
        parent = tree[bn]
        world_m[bn] = world_m[parent] @ local_m if parent else local_m
        if bn in weighted:
            idx, wcoords = weighted[bn]
            z_acc[idx] += wcoords @ np.array(world_m[bn][2], dtype=np.float64)
    return float(z_acc.min())


def sample_world_verts(objs: List[bpy.types.Object]) -> np.ndarray:
    dg = bpy.context.evaluated_depsgraph_get()
    chunks = []
    for o in objs:
        ev = o.evaluated_get(dg)
        me = ev.data
        co = np.empty(3 * len(me.vertices), dtype=np.float32)
        me.vertices.foreach_get("co", co)
        mw = np.array(ev.matrix_world, dtype=np.float32)
        pts = co.reshape(-1, 3) @ mw[:3, :3].T + mw[:3, 3]
        chunks.append(pts)
    return np.concatenate(chunks, axis=0)


def make_text_material(name: str, rgba: Tuple[float, float, float, float]) -> bpy.types.Material:
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = rgba
    em.inputs["Strength"].default_value = 1.0
    nt.links.new(em.outputs[0], out.inputs["Surface"])
    return mat


def add_flat_label(
    name: str,
    text: str,
    location: Tuple[float, float, float],
    size: float,
    mat: bpy.types.Material,
    align_x: str = "CENTER",
    align_y: str = "TOP",
    collection=None,
) -> bpy.types.Object:
    curve = bpy.data.curves.new(name=f"Txt_{name}", type="FONT")
    curve.body = text
    curve.size = size
    curve.align_x = align_x
    curve.align_y = align_y
    curve.extrude = 0.0
    obj = bpy.data.objects.new(name=f"Lbl_{name}", object_data=curve)
    (collection or bpy.context.scene.collection).objects.link(obj)
    obj.data.materials.append(mat)
    obj.location = location
    obj.rotation_euler = (math.pi * 0.5, 0.0, 0.0)
    obj.visible_shadow = False
    return obj


def add_area_light(
    name: str,
    location: Tuple[float, float, float],
    target: Tuple[float, float, float],
    energy: float,
    size: float,
    color=(1.0, 1.0, 1.0),
    collection=None,
) -> None:
    ld = bpy.data.lights.new(name=name, type="AREA")
    ld.energy = energy
    ld.size = size
    ld.color = color
    lo = bpy.data.objects.new(name, ld)
    (collection or bpy.context.scene.collection).objects.link(lo)
    lo.location = Vector(location)
    lo.rotation_euler = (Vector(target) - lo.location).to_track_quat("-Z", "Y").to_euler()


def build_blocking_sheet(
    rig: bpy.types.Object,
    pieces: List[bpy.types.Object],
    actions: Dict[str, bpy.types.Action],
    out_path: Path,
    rot_z_deg: float,
    title_text: str,
    samples: int,
) -> None:
    """Renderiza una hoja 2x4 sobre Madara (altura 10.0) preservando UVs y textura."""
    sc = bpy.context.scene
    col = bpy.data.collections.new("BlockingSheet")
    sc.collection.children.link(col)

    rows_spec = [
        (
            "Walk_Agile",
            "CAMINATA ÁGIL (VARÓN)  —  Walk_Agile  (41 frames @ 30 FPS)",
            [
                (1, "Contacto (f1)"),
                (11, "Pasaje (f11)"),
                (21, "Contacto opuesto (f21)"),
                (31, "Pasaje opuesto (f31)"),
            ],
        ),
        (
            "Run_Ninja",
            "CARRERA NINJA (NARUTO)  —  Run_Ninja  (25 frames @ 30 FPS)",
            [
                (1, "Contacto (f1)"),
                (4, "Compresión (f4)"),
                (10, "Zancada aérea (f10)"),
                (13, "Contacto opuesto (f13)"),
            ],
        ),
    ]

    # Madara mide 10.0 unidades (1.68 m -> 10.0 u => ~5.95x respecto a Fana)
    s = 10.0 / 1.68
    cell_x = 2.22 * s
    row_z = [2.42 * s, 0.0]

    temp_objs: List[bpy.types.Object] = []
    temp_meshes: List[bpy.types.Mesh] = []

    def activate(act):
        rig.animation_data.action = act
        if act and len(act.slots):
            rig.animation_data.action_slot = act.slots[0]

    for r_idx, (clip_name, _row_title, poses) in enumerate(rows_spec):
        act = actions[clip_name]
        activate(act)
        z_floor = row_z[r_idx]
        for c_idx, (frame_no, _caption) in enumerate(poses):
            sc.frame_set(frame_no)
            dg = bpy.context.evaluated_depsgraph_get()
            x_pos = (c_idx - 1.5) * cell_x

            pivot = bpy.data.objects.new(f"Cell_{clip_name}_{frame_no}", None)
            col.objects.link(pivot)
            pivot.location = (x_pos, 0.0, z_floor)
            pivot.rotation_euler = (0.0, 0.0, math.radians(rot_z_deg))
            temp_objs.append(pivot)

            for src in pieces:
                ev = src.evaluated_get(dg)
                me = bpy.data.meshes.new_from_object(ev, preserve_all_data_layers=True, depsgraph=dg)
                me.transform(ev.matrix_world)
                dup = bpy.data.objects.new(f"Snap_{clip_name}_{frame_no}_{src.name}", me)
                col.objects.link(dup)
                dup.parent = pivot
                temp_objs.append(dup)
                temp_meshes.append(me)

    for o in pieces:
        o.hide_render = True
    rig.hide_render = True

    floor_mat = make_text_material("FloorLineMat", (0.18, 0.14, 0.14, 1.0))
    title_mat = make_text_material("TitleMat", (0.28, 0.07, 0.08, 1.0))
    row_bg_mat = make_text_material("BadgeMat", (0.42, 0.09, 0.10, 1.0))
    row_txt_mat = make_text_material("BadgeTxtMat", (0.98, 0.96, 0.94, 1.0))
    cap_mat = make_text_material("CaptionMat", (0.14, 0.13, 0.15, 1.0))

    sheet_w = 4.0 * cell_x
    for r_idx, (_clip_name, row_title, poses) in enumerate(rows_spec):
        z_floor = row_z[r_idx]
        bpy.ops.mesh.primitive_plane_add(size=1.0, location=(0.0, -0.02 * s, z_floor))
        bar = bpy.context.object
        bar.scale = (sheet_w, 0.018 * s, 1.0)
        bar.rotation_euler = (math.pi * 0.5, 0.0, 0.0)
        bar.data.materials.append(floor_mat)
        bar.visible_shadow = False
        temp_objs.append(bar)
        col.objects.link(bar)
        if bar.name in sc.collection.objects:
            sc.collection.objects.unlink(bar)

        badge_w = 4.70 * s
        bpy.ops.mesh.primitive_plane_add(
            size=1.0,
            location=(-sheet_w * 0.5 + badge_w * 0.5, -0.05 * s, z_floor + 2.02 * s),
        )
        badge = bpy.context.object
        badge.scale = (badge_w, 0.24 * s, 1.0)
        badge.rotation_euler = (math.pi * 0.5, 0.0, 0.0)
        badge.data.materials.append(row_bg_mat)
        badge.visible_shadow = False
        temp_objs.append(badge)
        col.objects.link(badge)
        if badge.name in sc.collection.objects:
            sc.collection.objects.unlink(badge)

        temp_objs.append(
            add_flat_label(
                f"RowTitle_{r_idx}",
                row_title,
                (-sheet_w * 0.5 + 0.14 * s, -0.08 * s, z_floor + 2.02 * s),
                0.14 * s,
                row_txt_mat,
                align_x="LEFT",
                align_y="CENTER",
                collection=col,
            )
        )

        for c_idx, (_frame_no, caption) in enumerate(poses):
            x_pos = (c_idx - 1.5) * cell_x
            temp_objs.append(
                add_flat_label(
                    f"Cap_{r_idx}_{c_idx}",
                    caption,
                    (x_pos, -0.08 * s, z_floor - 0.11 * s),
                    0.135 * s,
                    cap_mat,
                    align_x="CENTER",
                    align_y="TOP",
                    collection=col,
                )
            )

    temp_objs.append(
        add_flat_label(
            "MainTitle",
            title_text,
            (0.0, -0.08 * s, 4.78 * s),
            0.20 * s,
            title_mat,
            align_x="CENTER",
            align_y="CENTER",
            collection=col,
        )
    )

    world = bpy.data.worlds.new("SheetWorld")
    sc.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.76, 0.74, 0.72, 1.0)
        bg.inputs[1].default_value = 0.90

    # Iluminación de estudio más generosa para leer detalles oscuros del cabello y haori
    e_scale = s * s
    add_area_light("SheetKey", (4.5 * s, -10.5 * s, 6.2 * s), (0.0, 0.0, 2.2 * s), energy=640.0 * e_scale, size=6.5 * s, color=(1.0, 0.98, 0.96), collection=col)
    add_area_light("SheetFill", (-6.2 * s, -9.8 * s, 3.2 * s), (0.0, 0.0, 2.2 * s), energy=400.0 * e_scale, size=8.5 * s, color=(0.93, 0.96, 1.0), collection=col)
    add_area_light("SheetRim", (0.0, 7.8 * s, 5.8 * s), (0.0, 0.0, 2.2 * s), energy=360.0 * e_scale, size=9.5 * s, color=(1.0, 0.97, 0.95), collection=col)
    for lo in list(col.objects):
        if lo.type == "LIGHT":
            temp_objs.append(lo)

    cam_data = bpy.data.cameras.new("SheetCam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 10.45 * s
    cam_data.clip_end = 500.0
    cam_obj = bpy.data.objects.new("SheetCam", cam_data)
    col.objects.link(cam_obj)
    sc.camera = cam_obj
    cam_obj.location = (0.0, -14.0 * s, 2.34 * s)
    target = Vector((0.0, 0.0, 2.34 * s))
    cam_obj.rotation_euler = (target - cam_obj.location).to_track_quat("-Z", "Y").to_euler()
    temp_objs.append(cam_obj)

    sc.render.engine = "CYCLES"
    sc.render.film_transparent = False
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_adaptive_sampling = True
    sc.cycles.adaptive_threshold = 0.04
    try:
        sc.cycles.use_denoising = True
    except Exception:
        pass
    sc.cycles.max_bounces = 3
    vts = [i.identifier for i in sc.view_settings.bl_rna.properties["view_transform"].enum_items]
    sc.view_settings.view_transform = "AgX" if "AgX" in vts else "Standard"
    sc.view_settings.exposure = -0.20
    sc.render.resolution_x = 1920
    sc.render.resolution_y = 1080
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGB"
    sc.render.filepath = str(out_path)
    bpy.ops.render.render(write_still=True)
    print(f"RENDER OK: {out_path}", flush=True)

    for o in temp_objs:
        if o.name in bpy.data.objects:
            bpy.data.objects.remove(o, do_unlink=True)
    for m in temp_meshes:
        if m.name in bpy.data.meshes:
            bpy.data.meshes.remove(m, do_unlink=True)
    bpy.data.collections.remove(col)
    for o in pieces:
        o.hide_render = False
    rig.hide_render = False


def main() -> None:
    args = parse_args()
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    PREVIEW_DIR.mkdir(parents=True, exist_ok=True)

    orig_sha = digest(SRC_BLEND)
    assert orig_sha == EXPECTED_SHA256, f"SHA256 inesperado de Madara.blend: {orig_sha}"
    print(f"SRC SHA256 OK: {orig_sha}", flush=True)

    bpy.ops.wm.open_mainfile(filepath=str(SRC_BLEND))
    bpy.context.preferences.filepaths.save_version = 0

    sc = bpy.context.scene
    sc.render.fps = FPS
    sc.render.fps_base = 1

    rig = bpy.data.objects["Madara"]
    pieces = [o for o in sc.objects if o.type == "MESH"]
    bones = rig.data.bones
    bone_names = [b.name for b in bones]
    tree = {b.name: b.parent.name if b.parent else None for b in bones}
    assert len(bones) == 17, f"Se esperaban 17 huesos en Madara, hay {len(bones)}"

    # Re-vincular textura Madara_Albedo.png si es necesario y empaquetar
    atlas = bpy.data.materials.get("Madara | Sumi")
    if atlas and atlas.use_nodes:
        tex_node = next((n for n in atlas.node_tree.nodes if n.type == "TEX_IMAGE"), None)
        if tex_node:
            if ALBEDO_PNG.exists():
                im = bpy.data.images.load(str(ALBEDO_PNG), check_existing=True)
                im.colorspace_settings.name = "sRGB"
                if not im.packed_file:
                    im.pack()
                tex_node.image = im
                print(f"TEXTURA OK: {ALBEDO_PNG}", flush=True)

    # Suavizar el nacimiento de Mane y Mantle (idéntico a tools/madara_phase3.py) en memoria
    for o in pieces:
        if not o.vertex_groups:
            continue
        n = o.vertex_groups[0].name
        if n not in ("Mane", "Mantle"):
            continue
        parent_name = "Head" if n == "Mane" else "Root"
        g = o.vertex_groups.get(parent_name) or o.vertex_groups.new(name=parent_name)
        for v in o.data.vertices:
            z = (o.matrix_world @ v.co).z
            w = clamp01((z - 6.96) / 1.30 if n == "Mane" else (z - 3.56) / 0.88)
            if w > 0.0:
                g.add([v.index], w, "REPLACE")
                if w >= 1.0:
                    o.vertex_groups[n].remove([v.index])
                else:
                    o.vertex_groups[n].add([v.index], 1.0 - w, "REPLACE")

    all_pts = sample_world_verts(pieces)
    rig_height = float(all_pts[:, 2].max() - all_pts[:, 2].min())
    print(f"Madara height={rig_height:.4f}, bones={len(bones)}, meshes={len(pieces)}", flush=True)

    foot_cloud, foot_weighted = build_weighted_cloud(pieces, bone_names, name_filter=FOOT_MESH_NAMES)
    mantle_cloud, mantle_weighted = build_weighted_cloud(pieces, bone_names, name_filter=MANTLE_MESH_NAMES)
    all_cloud, all_weighted = build_weighted_cloud(pieces, bone_names, name_filter=None)

    pb = rig.pose.bones
    basis = {b.name: b.matrix_local.to_quaternion() for b in bones}

    def to_local_q(bone_name: str, world_q):
        return basis[bone_name].inverted() @ world_q @ basis[bone_name]

    rig.animation_data_create()

    def activate(act):
        rig.animation_data.action = act
        if act and len(act.slots):
            rig.animation_data.action_slot = act.slots[0]

    def clear_pose():
        activate(None)
        for p in pb:
            p.matrix_basis = Matrix.Identity(4)
        sc.frame_set(1)

    sampler = build_sampler(PROFILE_NAME)
    actions: Dict[str, bpy.types.Action] = {}

    for spec in AGILE_MALE_CLIP_SPECS:
        act = actions[spec.name] = bpy.data.actions.new(spec.name)
        act.use_fake_user = True
        act.use_cyclic = spec.looped
        activate(act)
        for frame_i, title in spec.events:
            act.pose_markers.new(title).frame = frame_i

        last_q = {}
        min_foot_zs: List[float] = []
        min_mantle_zs: List[float] = []
        min_all_zs: List[float] = []

        for f in range(spec.frames + 1):
            raw_rot, raw_pos = sampler(spec.name, float(f))
            rot_map, pos, root_bone = map_pose_to_rig(raw_rot, raw_pos, bone_names, rig_height=rig_height)
            foot_min = eval_min_z(bones, tree, rot_map, foot_cloud, foot_weighted)
            pos.z = pos.z - foot_min

            for bname, wq in rot_map.items():
                pbone = pb[bname]
                pbone.rotation_mode = "QUATERNION"
                lq = to_local_q(bname, wq)
                if bname in last_q and lq.dot(last_q[bname]) < 0.0:
                    lq.negate()
                last_q[bname] = lq
                pbone.rotation_quaternion = lq
                pbone.keyframe_insert("rotation_quaternion", frame=f + 1, group=bname)

            root_pb = pb[root_bone]
            root_pb.location = basis[root_bone].inverted() @ pos
            root_pb.keyframe_insert("location", frame=f + 1, group=root_bone)

            min_foot_zs.append(foot_min + pos.z)
            min_mantle_zs.append(eval_min_z(bones, tree, rot_map, mantle_cloud, mantle_weighted) + pos.z)
            min_all_zs.append(eval_min_z(bones, tree, rot_map, all_cloud, all_weighted) + pos.z)

        sc.frame_set(1)
        pts_start = sample_world_verts(pieces)
        sc.frame_set(spec.frames + 1)
        pts_end = sample_world_verts(pieces)
        loop_err = float(np.linalg.norm(pts_end - pts_start, axis=1).max())
        assert loop_err < 0.001, f"Loop no cerrado en {spec.name}: {loop_err}"

        print(
            f"CLIP {spec.name}: frames={spec.frames + 1} loop_err={loop_err:.6f} "
            f"foot_z=[{min(min_foot_zs):.4f}, {max(min_foot_zs):.4f}] "
            f"mantle_z_min={min(min_mantle_zs):.4f} all_z_min={min(min_all_zs):.4f}",
            flush=True,
        )
        if spec.name == "Run_Ninja":
            print(
                f"  Run_Ninja keyframes foot_z: f1={min_foot_zs[0]:.4f} "
                f"f4={min_foot_zs[3]:.4f} f10(aerial)={min_foot_zs[9]:.4f} f13={min_foot_zs[12]:.4f}",
                flush=True,
            )
        clear_pose()

    sc.frame_start = 1
    sc.frame_end = 41
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND_OUT), compress=True)
    print(f"GUARDADO BLEND: {BLEND_OUT}", flush=True)

    if args.stage == "blocking":
        build_blocking_sheet(
            rig,
            pieces,
            actions,
            PREVIEW_DIR / "Paso2_Madara_Blocking_Lateral.png",
            rot_z_deg=90.0,
            title_text="PASO 2  —  VARÓN ÁGIL / CARRERA NINJA MADARA (VISTA LATERAL)",
            samples=args.samples,
        )
        build_blocking_sheet(
            rig,
            pieces,
            actions,
            PREVIEW_DIR / "Paso2_Madara_Blocking_3Cuartos.png",
            rot_z_deg=38.0,
            title_text="PASO 2  —  VARÓN ÁGIL / CARRERA NINJA MADARA (VISTA 3/4)",
            samples=args.samples,
        )

    final_sha = digest(SRC_BLEND)
    assert final_sha == orig_sha, "Madara.blend original fue modificado!"
    print(f"SHA256 OK (original intacto): {final_sha}", flush=True)


if __name__ == "__main__":
    main()
