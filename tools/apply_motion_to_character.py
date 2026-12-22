"""Aplicador universal de la biblioteca de movimientos base (17 clips) en Blender 5.3.

Aplica cualquiera de los 17 clips de `tools/miniboss_base_motion.py` sobre cualquier
personaje `.blend` compatible con rig de 17 huesos (`Root/Spine`) o 22 huesos
(`Root/Pelvis/Torso`), SIN modificar nunca el `.blend` original (verifica SHA256).

Ejemplos:
  # Locomoción femenina en Fana (con exportación FBX)
  blender --background --factory-startup --python-exit-code 1 \
    --python tools/apply_motion_to_character.py -- \
    --blend art/Bosses/Fana/Fana.blend \
    --out-dir art/Bosses/Fana/MovimientosFemeninos \
    --preset female --export-fbx

  # Locomoción masculina ágil + carrera ninja en Madara (con exportación FBX)
  blender --background --factory-startup --python-exit-code 1 \
    --python tools/apply_motion_to_character.py -- \
    --blend art/Bosses/Madara/Madara.blend \
    --out-dir art/Bosses/Madara/MovimientosAgiles \
    --preset agile_male --smooth-secondary --export-fbx

  # Solo Run_Ninja en cualquier personaje nuevo
  blender --background --factory-startup --python-exit-code 1 \
    --python tools/apply_motion_to_character.py -- \
    --blend art/Bosses/MiPersonaje/MiPersonaje.blend \
    --out-dir art/Bosses/MiPersonaje/Movimientos \
    --clips Run_Ninja --profile shinobi_agile --export-fbx
"""
from __future__ import annotations

import argparse
import hashlib
import json
import sys
from pathlib import Path
from typing import Dict, List, Tuple

import bpy
import numpy as np
from mathutils import Matrix

ROOT = Path(__file__).resolve().parents[1]
TOOLS_DIR = Path(__file__).resolve().parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

from miniboss_base_motion import (  # noqa: E402
    AGILE_MALE_CLIP_SPECS,
    ALL_CLIP_SPECS,
    ARCHETYPE_PROFILES,
    CLIP_MAP,
    CLIP_SPECS,
    FEMALE_CLIP_SPECS,
    FPS,
    build_sampler,
    map_pose_to_rig,
)

PRESETS: Dict[str, Tuple[List[str], str]] = {
    "female": ([s.name for s in FEMALE_CLIP_SPECS], "female_graceful"),
    "agile_male": ([s.name for s in AGILE_MALE_CLIP_SPECS], "shinobi_agile"),
    "ninja": ([s.name for s in AGILE_MALE_CLIP_SPECS], "shinobi_agile"),
    "heavy_13": ([s.name for s in CLIP_SPECS], "beast_brawler"),
    "all_17": ([s.name for s in ALL_CLIP_SPECS], "shinobi_agile"),
}

FOOT_NAME_TOKENS = ("foot", "boot", "leg", "shinobi", "sarashi", "shoe", "sandal")
SECONDARY_BONE_PARENTS = {
    "Mane": "Head",
    "Mantle": "Root",
    "Tabard": "Pelvis",
}


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def clamp01(v: float) -> float:
    return min(1.0, max(0.0, v))


def parse_args() -> argparse.Namespace:
    argv = sys.argv
    argv = argv[argv.index("--") + 1 :] if "--" in argv else []
    parser = argparse.ArgumentParser(description="Aplica clips de miniboss_base_motion.py a un .blend.")
    parser.add_argument("--blend", required=True, help="Ruta del .blend original (no se modifica).")
    parser.add_argument("--out-dir", required=True, help="Carpeta destino para .blend, manifest y FBX.")
    parser.add_argument("--preset", choices=tuple(PRESETS.keys()), help="Grupo predefinido de clips.")
    parser.add_argument("--clips", nargs="+", help="Lista explícita de clips (ej. Walk_Female Run_Ninja).")
    parser.add_argument("--profile", choices=tuple(ARCHETYPE_PROFILES.keys()), help="Perfil paramétrico.")
    parser.add_argument("--rig-name", help="Nombre del objeto Armature (auto-detecta si se omite).")
    parser.add_argument("--foot-meshes", nargs="+", help="Nombres de mallas de pies para contacto con Z=0.")
    parser.add_argument("--smooth-secondary", action="store_true", help="Suaviza nacimiento de Mane/Mantle en memoria.")
    parser.add_argument("--export-fbx", action="store_true", help="Exporta cada clip a Animaciones/<Clip>.fbx.")
    parser.add_argument("--fbx-forward", default="-Z", help="Eje forward para export FBX (default: -Z).")
    parser.add_argument("--fbx-scale", default="FBX_SCALE_ALL", help="apply_scale_options FBX (default: FBX_SCALE_ALL).")
    parser.add_argument("--save-name", help="Nombre del archivo .blend de salida (sin extensión).")
    return parser.parse_args(argv)


def resolve_path(raw: str) -> Path:
    p = Path(raw)
    return p if p.is_absolute() else (ROOT / p)


def detect_foot_meshes(pieces: List[bpy.types.Object], explicit: List[str] | None) -> List[str]:
    if explicit:
        found = [o.name for o in pieces if o.name in set(explicit)]
        if found:
            return found
        raise ValueError(f"Ninguna malla de --foot-meshes existe en la escena: {explicit}")

    # 1) Por nombres característicos
    by_name = [o.name for o in pieces if any(tok in o.name.lower() for tok in FOOT_NAME_TOKENS)]
    if by_name:
        return by_name

    # 2) Por vertex groups vinculados a huesos Foot.L/R
    by_vg = []
    for o in pieces:
        vg_names = {g.name for g in o.vertex_groups}
        if vg_names.intersection({"Foot.L", "Foot.R"}):
            by_vg.append(o.name)
    if by_vg:
        return by_vg

    # 3) Fallback: todas las mallas
    return [o.name for o in pieces]


def smooth_secondary_weights(pieces: List[bpy.types.Object], bone_names: set[str], rig_height: float) -> None:
    """Suaviza la transición superior de piezas rígidas Mane/Mantle/Tabard en memoria."""
    for o in pieces:
        if not o.vertex_groups:
            continue
        primary = o.vertex_groups[0].name
        parent_name = SECONDARY_BONE_PARENTS.get(primary)
        if not parent_name or parent_name not in bone_names:
            continue
        zs = [(o.matrix_world @ v.co).z for v in o.data.vertices]
        z_max = max(zs)
        z_span = max(1e-4, z_max - min(zs))
        # Zona de mezcla en el 28% superior de la pieza
        band_lo = z_max - min(z_span * 0.35, rig_height * 0.13)
        band_hi = z_max
        g = o.vertex_groups.get(parent_name) or o.vertex_groups.new(name=parent_name)
        for v, z in zip(o.data.vertices, zs):
            w = clamp01((z - band_lo) / max(1e-5, (band_hi - band_lo)))
            if w > 0.0:
                g.add([v.index], w, "REPLACE")
                if w >= 1.0:
                    o.vertex_groups[primary].remove([v.index])
                else:
                    o.vertex_groups[primary].add([v.index], 1.0 - w, "REPLACE")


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


def main() -> None:
    args = parse_args()
    blend_path = resolve_path(args.blend)
    out_dir = resolve_path(args.out_dir)
    clips_dir = out_dir / "Animaciones"
    out_dir.mkdir(parents=True, exist_ok=True)
    if args.export_fbx:
        clips_dir.mkdir(parents=True, exist_ok=True)

    # Resolver lista de clips y perfil
    if args.clips:
        unknown = [c for c in args.clips if c not in CLIP_MAP]
        if unknown:
            raise ValueError(f"Clips desconocidos: {unknown}. Disponibles: {list(CLIP_MAP.keys())}")
        clip_names = list(args.clips)
        default_profile = PRESETS[args.preset][1] if args.preset else "shinobi_agile"
    elif args.preset:
        clip_names, default_profile = PRESETS[args.preset]
    else:
        raise ValueError("Debes indicar --preset o --clips.")

    profile_name = args.profile or default_profile
    orig_sha = digest(blend_path)
    print(f"SRC: {blend_path} (SHA256={orig_sha})", flush=True)

    bpy.ops.wm.open_mainfile(filepath=str(blend_path))
    bpy.context.preferences.filepaths.save_version = 0

    sc = bpy.context.scene
    sc.render.fps = FPS
    sc.render.fps_base = 1

    # Detectar Armature y mallas
    if args.rig_name:
        rig = bpy.data.objects[args.rig_name]
    else:
        arms = [o for o in sc.objects if o.type == "ARMATURE"]
        if len(arms) != 1:
            raise ValueError(f"Se esperaba 1 Armature (encontrados: {[a.name for a in arms]}). Usa --rig-name.")
        rig = arms[0]

    pieces = [o for o in sc.objects if o.type == "MESH"]
    bones = rig.data.bones
    bone_names = [b.name for b in bones]
    bone_set = set(bone_names)
    tree = {b.name: b.parent.name if b.parent else None for b in bones}

    all_pts = sample_world_verts(pieces)
    rig_height = float(all_pts[:, 2].max() - all_pts[:, 2].min())

    if args.smooth_secondary:
        smooth_secondary_weights(pieces, bone_set, rig_height)

    foot_mesh_names = detect_foot_meshes(pieces, args.foot_meshes)
    foot_cloud, foot_weighted = build_weighted_cloud(pieces, bone_names, name_filter=set(foot_mesh_names))
    print(f"RIG: {rig.name} ({len(bones)} huesos, H={rig_height:.4f}), foot_meshes={len(foot_mesh_names)}", flush=True)

    # Asegurar que cualquier imagen externa existente se empaquete si es posible (para FBX embed)
    for im in bpy.data.images:
        if im.source == "FILE" and not im.packed_file and im.filepath:
            abs_p = Path(bpy.path.abspath(im.filepath))
            if abs_p.is_file():
                try:
                    im.pack()
                except Exception:
                    pass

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

    sampler = build_sampler(profile_name)
    actions: Dict[str, bpy.types.Action] = {}
    clip_reports: Dict[str, dict] = {}

    for cname in clip_names:
        spec = CLIP_MAP[cname]
        act = actions[cname] = bpy.data.actions.new(cname)
        act.use_fake_user = True
        act.use_cyclic = spec.looped
        activate(act)
        for frame_i, ev_name in spec.events:
            act.pose_markers.new(ev_name).frame = frame_i

        last_q = {}
        foot_zs: List[float] = []
        root_bone_used = "Root"

        for f in range(spec.frames + 1):
            raw_rot, raw_pos = sampler(cname, float(f))
            rot_map, pos, root_bone_used = map_pose_to_rig(raw_rot, raw_pos, bone_names, rig_height=rig_height)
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

            root_pb = pb[root_bone_used]
            root_pb.location = basis[root_bone_used].inverted() @ pos
            root_pb.keyframe_insert("location", frame=f + 1, group=root_bone_used)
            foot_zs.append(foot_min + pos.z)

        loop_err = None
        if spec.looped:
            sc.frame_set(1)
            pts_start = sample_world_verts(pieces)
            sc.frame_set(spec.frames + 1)
            pts_end = sample_world_verts(pieces)
            loop_err = float(np.linalg.norm(pts_end - pts_start, axis=1).max())
            assert loop_err < 0.001, f"Loop no cerrado en {cname}: {loop_err}"

        clip_reports[cname] = {
            "category": spec.category,
            "priority": spec.priority,
            "looped": spec.looped,
            "frames": spec.frames + 1,
            "durationSeconds": round(spec.frames / FPS, 4),
            "events": [{"frame": fr, "name": ev} for fr, ev in spec.events],
            "sampleFrame": spec.sample_frame,
            "description": spec.description,
            "loopError": loop_err,
            "footZRange": [round(min(foot_zs), 5), round(max(foot_zs), 5)],
            "file": f"Animaciones/{cname}.fbx" if args.export_fbx else None,
        }
        print(
            f"CLIP {cname}: frames={spec.frames + 1} loop_err={loop_err} "
            f"foot_z=[{min(foot_zs):.4f}, {max(foot_zs):.4f}]",
            flush=True,
        )
        clear_pose()

    save_stem = args.save_name or f"{blend_path.stem}_Movimientos"
    blend_out = out_dir / f"{save_stem}.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_out), compress=True)
    print(f"GUARDADO BLEND: {blend_out}", flush=True)

    if args.export_fbx:
        bpy.ops.object.select_all(action="DESELECT")
        rig.select_set(True)
        for o in pieces:
            o.select_set(True)
        bpy.context.view_layer.objects.active = rig

        for cname in clip_names:
            spec = CLIP_MAP[cname]
            activate(actions[cname])
            sc.frame_start = 1
            sc.frame_end = spec.frames + 1
            sc.frame_set(1)
            fbx_path = clips_dir / f"{cname}.fbx"
            bpy.ops.export_scene.fbx(
                filepath=str(fbx_path),
                use_selection=True,
                object_types={"ARMATURE", "MESH"},
                apply_scale_options=args.fbx_scale,
                axis_forward=args.fbx_forward,
                axis_up="Y",
                add_leaf_bones=False,
                use_armature_deform_only=False,
                use_mesh_modifiers=False,
                use_triangles=True,
                path_mode="COPY",
                embed_textures=True,
                bake_anim=True,
                bake_anim_use_all_bones=True,
                bake_anim_use_nla_strips=False,
                bake_anim_use_all_actions=False,
                bake_anim_force_startend_keying=True,
                bake_anim_step=1,
                bake_anim_simplify_factor=0,
            )
            print(f"FBX OK: {fbx_path} ({fbx_path.stat().st_size} bytes)", flush=True)
            clear_pose()

    final_sha = digest(blend_path)
    assert final_sha == orig_sha, f"El archivo original {blend_path} fue modificado!"

    def rel_str(p: Path) -> str:
        try:
            return str(p.relative_to(ROOT)).replace("\\", "/")
        except ValueError:
            return str(p).replace("\\", "/")

    manifest = {
        "character": blend_path.stem,
        "sourceBlend": rel_str(blend_path),
        "sourceSha256": orig_sha,
        "outputBlend": rel_str(blend_out),
        "profile": {
            "name": profile_name,
            "speedScale": ARCHETYPE_PROFILES[profile_name].speed_scale,
            "leanBias": ARCHETYPE_PROFILES[profile_name].lean_bias,
            "crouchBias": ARCHETYPE_PROFILES[profile_name].crouch_bias,
            "armSpread": ARCHETYPE_PROFILES[profile_name].arm_spread,
            "aggression": ARCHETYPE_PROFILES[profile_name].aggression,
            "guardAsym": ARCHETYPE_PROFILES[profile_name].guard_asym,
        },
        "fps": FPS,
        "bones": len(bones),
        "rigName": rig.name,
        "height": round(rig_height, 4),
        "footMeshesUsed": foot_mesh_names,
        "fbxExport": {
            "enabled": bool(args.export_fbx),
            "axisForward": args.fbx_forward,
            "axisUp": "Y",
            "applyScaleOptions": args.fbx_scale,
        },
        "parents": tree,
        "clips": clip_reports,
    }
    manifest_path = out_dir / "MotionManifest.json"
    manifest_path.write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"MANIFEST OK: {manifest_path}", flush=True)
    print(f"SHA256 OK (original intacto): {final_sha}", flush=True)


if __name__ == "__main__":
    main()
