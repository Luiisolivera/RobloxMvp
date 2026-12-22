"""Generador y render de blocking (Paso 2) para locomoción femenina en Fana.

Aplica `Walk_Female` (41f) y `Run_Female` (25f) de `tools/miniboss_base_motion.py`
sobre el rig de 17 huesos de `art/Bosses/Fana/Fana.blend` sin modificar el original.

Uso:
  blender --background --factory-startup --python-exit-code 1 \
    --python tools/fana_female_locomotion.py -- --stage blocking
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
    FEMALE_CLIP_SPECS,
    FPS,
    build_sampler,
    map_pose_to_rig,
)

SRC_BLEND = ROOT / "art" / "Bosses" / "Fana" / "Fana.blend"
OUT_DIR = ROOT / "art" / "Bosses" / "Fana" / "MovimientosFemeninos"
PREVIEW_DIR = OUT_DIR / "Previews"
BLEND_OUT = OUT_DIR / "Fana_MovimientosFemeninos.blend"

PROFILE_NAME = "female_graceful"
FOOT_MESH_NAMES = {"Body_Legs", "Accessory_Boots"}


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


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
    # Mirar hacia -Y (donde se sitúa la cámara ortográfica)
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
    """Renderiza una hoja 2x4 preservando texturas/UVs (rostro anime incluido)."""
    sc = bpy.context.scene
    col = bpy.data.collections.new("BlockingSheet")
    sc.collection.children.link(col)

    rows_spec = [
        (
            "Walk_Female",
            "CAMINATA FEMENINA  —  Walk_Female  (41 frames @ 30 FPS)",
            [
                (1, "Contacto (f1)"),
                (11, "Pasaje (f11)"),
                (21, "Contacto opuesto (f21)"),
                (31, "Pasaje opuesto (f31)"),
            ],
        ),
        (
            "Run_Female",
            "CARRERA FEMENINA  —  Run_Female  (25 frames @ 30 FPS)",
            [
                (1, "Contacto (f1)"),
                (4, "Compresión (f4)"),
                (10, "Zancada aérea (f10)"),
                (13, "Contacto opuesto (f13)"),
            ],
        ),
    ]

    cell_x = 1.98
    row_z = [2.42, 0.0]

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
                me.transform(src.matrix_world)
                dup = bpy.data.objects.new(f"Snap_{clip_name}_{frame_no}_{src.name}", me)
                col.objects.link(dup)
                dup.parent = pivot
                temp_objs.append(dup)
                temp_meshes.append(me)

    # Ocultar el rig animado original durante el render de la hoja
    for o in pieces:
        o.hide_render = True
    rig.hide_render = True

    # Líneas de suelo limpias + etiquetas
    floor_mat = make_text_material("FloorLineMat", (0.18, 0.14, 0.16, 1.0))
    title_mat = make_text_material("TitleMat", (0.18, 0.08, 0.12, 1.0))
    row_bg_mat = make_text_material("BadgeMat", (0.28, 0.11, 0.17, 1.0))
    row_txt_mat = make_text_material("BadgeTxtMat", (0.97, 0.95, 0.93, 1.0))
    cap_mat = make_text_material("CaptionMat", (0.16, 0.15, 0.17, 1.0))

    sheet_w = 4.0 * cell_x
    for r_idx, (_clip_name, row_title, poses) in enumerate(rows_spec):
        z_floor = row_z[r_idx]
        # Línea de suelo fina en Z = z_floor
        bpy.ops.mesh.primitive_plane_add(size=1.0, location=(0.0, -0.02, z_floor))
        bar = bpy.context.object
        bar.scale = (sheet_w, 0.016, 1.0)
        bar.rotation_euler = (math.pi * 0.5, 0.0, 0.0)
        bar.data.materials.append(floor_mat)
        bar.visible_shadow = False
        temp_objs.append(bar)
        col.objects.link(bar)
        if bar.name in sc.collection.objects:
            sc.collection.objects.unlink(bar)

        # Cabezal de fila (cinta burdeos estilo referencia de Fana)
        bpy.ops.mesh.primitive_plane_add(size=1.0, location=(-sheet_w * 0.5 + 2.02, -0.05, z_floor + 2.00))
        badge = bpy.context.object
        badge.scale = (4.04, 0.23, 1.0)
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
                (-sheet_w * 0.5 + 0.12, -0.08, z_floor + 2.00),
                0.135,
                row_txt_mat,
                align_x="LEFT",
                align_y="CENTER",
                collection=col,
            )
        )

        # Subtítulos de fase bajo la línea de suelo
        for c_idx, (_frame_no, caption) in enumerate(poses):
            x_pos = (c_idx - 1.5) * cell_x
            temp_objs.append(
                add_flat_label(
                    f"Cap_{r_idx}_{c_idx}",
                    caption,
                    (x_pos, -0.08, z_floor - 0.11),
                    0.125,
                    cap_mat,
                    align_x="CENTER",
                    align_y="TOP",
                    collection=col,
                )
            )

    # Título general arriba
    temp_objs.append(
        add_flat_label(
            "MainTitle",
            title_text,
            (0.0, -0.08, 4.74),
            0.19,
            title_mat,
            align_x="CENTER",
            align_y="CENTER",
            collection=col,
        )
    )

    # Fondo gris cálido claro (similar a la lámina oficial de Fana)
    world = bpy.data.worlds.new("SheetWorld")
    sc.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.72, 0.70, 0.68, 1.0)
        bg.inputs[1].default_value = 0.85

    # Iluminación de estudio limpia (frontal suave + fill + rim)
    add_area_light("SheetKey", (4.5, -10.5, 6.2), (0.0, 0.0, 2.2), energy=520.0, size=6.0, color=(1.0, 0.98, 0.96), collection=col)
    add_area_light("SheetFill", (-6.0, -9.5, 3.0), (0.0, 0.0, 2.2), energy=290.0, size=8.0, color=(0.93, 0.96, 1.0), collection=col)
    add_area_light("SheetRim", (0.0, 7.5, 5.5), (0.0, 0.0, 2.2), energy=260.0, size=9.0, color=(1.0, 0.97, 0.95), collection=col)
    # Quitar luces de la colección al limpiar
    for lo in list(col.objects):
        if lo.type == "LIGHT":
            temp_objs.append(lo)

    # Cámara ortográfica centrada en las 2 filas
    cam_data = bpy.data.cameras.new("SheetCam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 9.45
    cam_obj = bpy.data.objects.new("SheetCam", cam_data)
    col.objects.link(cam_obj)
    sc.camera = cam_obj
    cam_obj.location = (0.0, -14.0, 2.34)
    target = Vector((0.0, 0.0, 2.34))
    cam_obj.rotation_euler = (target - cam_obj.location).to_track_quat("-Z", "Y").to_euler()
    temp_objs.append(cam_obj)

    sc.render.engine = "CYCLES"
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
    sc.view_settings.exposure = -0.35
    sc.render.resolution_x = 1920
    sc.render.resolution_y = 1080
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGB"
    sc.render.filepath = str(out_path)
    bpy.ops.render.render(write_still=True)
    print(f"RENDER OK: {out_path}", flush=True)

    # Limpieza completa para no ensuciar el .blend ni siguientes hojas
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
    print(f"SRC SHA256: {orig_sha}", flush=True)

    bpy.ops.wm.open_mainfile(filepath=str(SRC_BLEND))
    bpy.context.preferences.filepaths.save_version = 0

    sc = bpy.context.scene
    sc.render.fps = FPS
    sc.render.fps_base = 1

    rig = bpy.data.objects["Fana"]
    pieces = [o for o in sc.objects if o.type == "MESH"]
    bones = rig.data.bones
    bone_names = [b.name for b in bones]
    tree = {b.name: b.parent.name if b.parent else None for b in bones}
    assert len(bones) == 17, f"Se esperaban 17 huesos en Fana, hay {len(bones)}"

    # Calcular altura total en reposo
    all_pts = sample_world_verts(pieces)
    rig_height = float(all_pts[:, 2].max() - all_pts[:, 2].min())
    print(f"Fana height={rig_height:.4f}m, bones={len(bones)}, meshes={len(pieces)}", flush=True)

    # Nubes ponderadas: pies/botas para contacto exacto con suelo + túnica para auditoría
    foot_cloud, foot_weighted = build_weighted_cloud(pieces, bone_names, name_filter=FOOT_MESH_NAMES)
    tunic_cloud, tunic_weighted = build_weighted_cloud(pieces, bone_names, name_filter={"Accessory_BurgundyTunic"})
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

    for spec in FEMALE_CLIP_SPECS:
        act = actions[spec.name] = bpy.data.actions.new(spec.name)
        act.use_fake_user = True
        act.use_cyclic = spec.looped
        activate(act)
        for frame_i, title in spec.events:
            act.pose_markers.new(title).frame = frame_i

        last_q = {}
        min_foot_zs: List[float] = []
        min_tunic_zs: List[float] = []
        min_all_zs: List[float] = []

        for f in range(spec.frames + 1):
            raw_rot, raw_pos = sampler(spec.name, float(f))
            rot_map, pos, root_bone = map_pose_to_rig(raw_rot, raw_pos, bone_names, rig_height=rig_height)
            # Contacto exacto de pies/botas con Z = 0 + lift aéreo positivo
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

            # Auditoría por frame
            min_foot_zs.append(foot_min + pos.z)
            tunic_z = eval_min_z(bones, tree, rot_map, tunic_cloud, tunic_weighted) + pos.z
            all_z = eval_min_z(bones, tree, rot_map, all_cloud, all_weighted) + pos.z
            min_tunic_zs.append(tunic_z)
            min_all_zs.append(all_z)

        # Verificar cierre de loop (f=1 vs f=frames+1)
        sc.frame_set(1)
        pts_start = sample_world_verts(pieces)
        sc.frame_set(spec.frames + 1)
        pts_end = sample_world_verts(pieces)
        loop_err = float(np.linalg.norm(pts_end - pts_start, axis=1).max())
        assert loop_err < 0.001, f"Loop no cerrado en {spec.name}: {loop_err}"

        print(
            f"CLIP {spec.name}: frames={spec.frames + 1} loop_err={loop_err:.6f} "
            f"foot_z=[{min(min_foot_zs):.4f}, {max(min_foot_zs):.4f}] "
            f"tunic_z_min={min(min_tunic_zs):.4f} all_z_min={min(min_all_zs):.4f}",
            flush=True,
        )
        if spec.name == "Run_Female":
            # Confirmar despegue aéreo en frame 10 (f=9 interno)
            print(
                f"  Run_Female keyframes foot_z: f1={min_foot_zs[0]:.4f} "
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
            PREVIEW_DIR / "Paso2_Blocking_Lateral.png",
            rot_z_deg=90.0,
            title_text="PASO 2  —  BLOCKING POSES CLAVE (VISTA LATERAL)",
            samples=args.samples,
        )
        build_blocking_sheet(
            rig,
            pieces,
            actions,
            PREVIEW_DIR / "Paso2_Blocking_3Cuartos.png",
            rot_z_deg=38.0,
            title_text="PASO 2  —  BLOCKING POSES CLAVE (VISTA 3/4)",
            samples=args.samples,
        )

    final_sha = digest(SRC_BLEND)
    assert final_sha == orig_sha, "Fana.blend original fue modificado!"
    print(f"SHA256 OK (original intacto): {final_sha}", flush=True)


if __name__ == "__main__":
    main()
