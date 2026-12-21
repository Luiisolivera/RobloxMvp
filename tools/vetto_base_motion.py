"""Generador Paso 1 para Vetto: 13 movimientos base reutilizables (0 ataques).

Preserva intactos:
- art/Personajes/Vetto/Vetto.blend (original SHA256 verificado antes y después)
- art/Personajes/Vetto/Fase3/

Genera en art/Personajes/Vetto/MovimientosBase/:
- Vetto_MovimientosBase.blend (editable, 268 piezas + 13 acciones)
- Vetto_MovimientosBase.fbx (malla unida VettoBody, pose base)
- Animaciones/<Clip>.fbx (13 clips a 30 FPS)
- Texturas/Vetto_*.png (paleta PBR)
- MotionManifest.json
"""
from __future__ import annotations

import hashlib
import json
import sys
from math import cos, pi, sin
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix

ROOT = Path(__file__).resolve().parents[1]
TOOLS_DIR = Path(__file__).resolve().parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

from miniboss_base_motion import (  # noqa: E402
    ARCHETYPE_PROFILES,
    CLIP_SPECS,
    FPS,
    build_sampler,
)

BASE_DIR = ROOT / "art" / "Personajes" / "Vetto"
SRC_BLEND = BASE_DIR / "Vetto.blend"
OUT_DIR = BASE_DIR / "MovimientosBase"
CLIPS_DIR = OUT_DIR / "Animaciones"
TEX_DIR = OUT_DIR / "Texturas"

EXPECTED_SHA256 = "615401f7320e20862f45111a51c4aacc103437c785234366cb6690f937f7c86f"
PROFILE_NAME = "beast_brawler"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def clamp(v: float) -> float:
    return min(1.0, max(0.0, v))


def main() -> None:
    for d in (OUT_DIR, CLIPS_DIR, TEX_DIR):
        d.mkdir(parents=True, exist_ok=True)

    original_hash = digest(SRC_BLEND)
    assert bpy.app.background, "Ejecutar en modo background (-b)"
    assert original_hash == EXPECTED_SHA256, f"SHA256 inesperado de Vetto.blend: {original_hash}"

    bpy.ops.wm.open_mainfile(filepath=str(SRC_BLEND))
    bpy.context.preferences.filepaths.save_version = 0

    sc = bpy.context.scene
    sc.render.fps = FPS
    sc.render.fps_base = 1

    rig = bpy.data.objects["Vetto"]
    pieces = [o for o in sc.objects if o.type == "MESH"]
    bones = rig.data.bones
    tree = {b.name: b.parent.name if b.parent else None for b in bones}

    assert len(bones) == 22, f"Se esperaban 22 huesos, hay {len(bones)}"
    assert len(pieces) == 268, f"Se esperaban 268 piezas, hay {len(pieces)}"
    assert list(tree.values()).count(None) == 1
    assert all(
        o.parent == rig and o.modifiers[0].object == rig and o["joint"] in bones
        for o in pieces
    )
    assert all(
        b.length > 0.01 and (b.name == "Root" or b.parent_recursive[-1].name == "Root")
        for b in bones
    )

    def stats() -> tuple[int, int]:
        return (
            sum(len(o.data.vertices) for o in pieces),
            sum(len(o.data.loop_triangles) for o in pieces),
        )

    initial_stats = stats()
    assert initial_stats[1] == 15750, f"Triángulos inesperados: {initial_stats[1]}"

    # Conectar únicamente articulaciones que comparten posición exacta
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for eb in rig.data.edit_bones:
        if eb.parent and (eb.head - eb.parent.tail).length < 1e-5:
            eb.use_connect = True
    bpy.ops.object.mode_set(mode="OBJECT")

    # Suavizar el nacimiento de melena, faldones y tabardo para evitar grietas en pose
    for o in pieces:
        joint_name = o["joint"]
        if joint_name.startswith(("Mane", "Drape")) or joint_name == "Tabard":
            parent_bone = "Head" if joint_name.startswith("Mane") else "Pelvis"
            g = o.vertex_groups.get(parent_bone) or o.vertex_groups.new(name=parent_bone)
            for v in o.data.vertices:
                z = (o.matrix_world @ v.co).z
                w = clamp((z - 7.1) / 1.58) if parent_bone == "Head" else clamp((z - 4.14) / 0.96)
                if w > 0.0:
                    g.add([v.index], w, "REPLACE")
                    if w >= 1.0:
                        o.vertex_groups[joint_name].remove([v.index])
                    else:
                        o.vertex_groups[joint_name].add([v.index], 1.0 - w, "REPLACE")

    # Anclas de VFX sin añadir huesos ni polígonos
    fx_anchors = [
        ("FX_Fist.L", "Hand.L"),
        ("FX_Fist.R", "Hand.R"),
        ("FX_Foot.L", "Foot.L"),
        ("FX_Foot.R", "Foot.R"),
        ("FX_Torso", "Torso"),
    ]
    for anchor_name, bone_name in fx_anchors:
        e = bpy.data.objects.new(anchor_name, None)
        rig.users_collection[0].objects.link(e)
        e.empty_display_type = "SPHERE"
        e.empty_display_size = 0.09
        e.parent = rig
        e.parent_type = "BONE"
        e.parent_bone = bone_name
        e.location = (0.0, 0.0, 0.0)

    # Afinar respuesta PBR de adornos y telas conservando paleta original
    mat_tuning = [
        ("gold", "efb646", 0.68, 0.28),
        ("shine", "ffe8a1", 0.58, 0.22),
        ("brass", "b77831", 0.62, 0.36),
        ("purple", "48236b", 0.24, 0.32),
        ("violet", "7548a4", 0.22, 0.31),
        ("plum", "2c163f", 0.15, 0.42),
    ]
    for mname, hexcode, metal, rough in mat_tuning:
        if mname not in bpy.data.materials:
            continue
        mat = bpy.data.materials[mname]
        bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        mat.diffuse_color = tuple(
            ((int(hexcode[j : j + 2], 16) / 255.0 + 0.055) / 1.055) ** 2.4
            for j in (0, 2, 4)
        ) + (1.0,)
        bsdf.inputs["Base Color"].default_value = mat.diffuse_color
        bsdf.inputs["Metallic"].default_value = metal
        bsdf.inputs["Roughness"].default_value = rough

    def save_png(img_name: str, pix: np.ndarray, alpha: bool = False) -> bpy.types.Image:
        h, w = pix.shape[:2]
        im = bpy.data.images.new(img_name, width=w, height=h, alpha=alpha)
        im.pixels.foreach_set(np.ascontiguousarray(pix, dtype=np.float32).ravel())
        im.update()
        im.filepath_raw = str(TEX_DIR / f"{img_name}.png")
        im.file_format = "PNG"
        im.save()
        im.pack()
        im.use_fake_user = True
        return im

    mat_names = sorted({m.name for o in pieces for m in o.data.materials})
    pal = np.ones((3, 8, 8, 4), dtype=np.float32)
    for j, mname in enumerate(mat_names):
        m = bpy.data.materials[mname]
        bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        pal[0, j // 8, j % 8, :3] = np.maximum(
            0.0, 1.055 * (np.array(m.diffuse_color[:3]) ** (1.0 / 2.4)) - 0.055
        )
        for i, inp in ((1, "Metallic"), (2, "Roughness")):
            pal[i, j // 8, j % 8, :3] = bsdf.inputs[inp].default_value

    imgs = [
        save_png(f"Vetto_{label}", arr.repeat(32, 0).repeat(32, 1))
        for label, arr in zip(("Albedo", "Metalness", "Roughness"), pal)
    ]

    for o in pieces:
        me = o.data
        uv = me.uv_layers.get("Palette") or me.uv_layers.new(name="Palette")
        for poly in me.polygons:
            idx = mat_names.index(me.materials[poly.material_index].name)
            n_verts = len(poly.loop_indices)
            for i, loop_i in enumerate(poly.loop_indices):
                ang = 2.0 * pi * i / n_verts
                uv.data[loop_i].uv = (
                    (idx % 8 + 0.5 + 0.21 * cos(ang)) / 8.0,
                    (idx // 8 + 0.5 + 0.21 * sin(ang)) / 8.0,
                )

    # Nube de vértices ponderada por hueso para contacto exacto con Z = 0
    cloud_list = []
    by_bone: dict[str, list[tuple[int, float]]] = {k: [] for k in tree}
    for o in pieces:
        vg_names = {g.index: g.name for g in o.vertex_groups}
        for v in o.data.vertices:
            assert 1 <= len(v.groups) <= 4
            assert abs(sum(g.weight for g in v.groups) - 1.0) < 1e-5
            vi = len(cloud_list)
            for g in v.groups:
                by_bone[vg_names[g.group]].append((vi, g.weight))
            co = o.matrix_world @ v.co
            cloud_list.append((co.x, co.y, co.z, 1.0))

    cloud = np.array(cloud_list, dtype=np.float64)
    weighted: dict[str, tuple[np.ndarray, np.ndarray]] = {}
    for bname, entries in by_bone.items():
        if not entries:
            continue
        arr = np.array(entries, dtype=np.float64)
        idx = arr[:, 0].astype(np.int64)
        w = arr[:, 1:2]
        weighted[bname] = (idx, cloud[idx] * w)

    def floor_height(rot_map: dict) -> float:
        world_m = {}
        z_acc = np.zeros(len(cloud), dtype=np.float64)
        for b in bones:
            bn = b.name
            pivot = b.head_local
            local_m = (
                Matrix.Translation(pivot)
                @ rot_map[bn].to_matrix().to_4x4()
                @ Matrix.Translation(-pivot)
            )
            world_m[bn] = world_m[tree[bn]] @ local_m if tree[bn] else local_m
            if bn in weighted:
                idx, wcoords = weighted[bn]
                z_acc[idx] += wcoords @ np.array(world_m[bn][2], dtype=np.float64)
        return float(z_acc.min())

    pb = rig.pose.bones
    basis = {b.name: b.matrix_local.to_quaternion() for b in bones}

    def to_local_q(bone_name: str, world_q):
        return basis[bone_name].inverted() @ world_q @ basis[bone_name]

    rig.animation_data_create()

    def activate(action):
        rig.animation_data.action = action
        if action and len(action.slots):
            rig.animation_data.action_slot = action.slots[0]

    def clear_pose():
        activate(None)
        for p in pb:
            p.matrix_basis = Matrix.Identity(4)
        sc.frame_set(1)

    sampler = build_sampler(PROFILE_NAME)
    actions = {}

    for spec in CLIP_SPECS:
        act = actions[spec.name] = bpy.data.actions.new(spec.name)
        act.use_fake_user = True
        act.use_cyclic = spec.looped
        activate(act)
        for frame_i, title in spec.events:
            act.pose_markers.new(title).frame = frame_i

        last_q = {}
        for f in range(spec.frames + 1):
            rot_map, pos = sampler(spec.name, float(f))
            # Mantener contacto exacto con Z=0 y añadir solo lift aéreo positivo
            pos.z = pos.z - floor_height(rot_map)
            for bname, wq in rot_map.items():
                pbone = pb[bname]
                pbone.rotation_mode = "QUATERNION"
                lq = to_local_q(bname, wq)
                if bname in last_q and lq.dot(last_q[bname]) < 0.0:
                    lq.negate()
                last_q[bname] = lq
                pbone.rotation_quaternion = lq
                pbone.keyframe_insert("rotation_quaternion", frame=f + 1, group=bname)
            pelvis_pb = pb["Pelvis"]
            pelvis_pb.location = basis["Pelvis"].inverted() @ pos
            pelvis_pb.keyframe_insert("location", frame=f + 1, group="Pelvis")

        assert int(round(act.frame_range[1])) == spec.frames + 1, (
            f"Rango inesperado para {spec.name}: {act.frame_range}"
        )
        print(f"CLIP {spec.name} frames={spec.frames + 1} loop={spec.looped}", flush=True)
        clear_pose()

    sc.frame_start = 1
    sc.frame_end = 97
    assert stats() == initial_stats
    assert digest(SRC_BLEND) == original_hash

    blend_out = OUT_DIR / "Vetto_MovimientosBase.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_out), compress=True)
    print(f"GUARDADO {blend_out}", flush=True)

    # Unir piezas únicamente después de guardar la versión editable
    atlas_mat = bpy.data.materials.new("Vetto_Atlas")
    atlas_mat.use_nodes = True
    bsdf = next(n for n in atlas_mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    tex_node = atlas_mat.node_tree.nodes.new("ShaderNodeTexImage")
    tex_node.image = imgs[0]
    atlas_mat.node_tree.links.new(tex_node.outputs[0], bsdf.inputs["Base Color"])

    bpy.ops.object.select_all(action="DESELECT")
    for o in pieces:
        o.data.materials.clear()
        o.data.materials.append(atlas_mat)
        o.select_set(True)
    bpy.context.view_layer.objects.active = pieces[0]
    bpy.ops.object.join()

    body = bpy.context.object
    body.name = "VettoBody"
    body.data.name = "VettoBody"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig

    def export_fbx(path: Path, animated: bool) -> None:
        bpy.ops.export_scene.fbx(
            filepath=str(path),
            use_selection=True,
            object_types={"ARMATURE", "MESH"},
            apply_scale_options="FBX_SCALE_UNITS",
            axis_forward="Z",
            axis_up="Y",
            add_leaf_bones=False,
            use_armature_deform_only=False,
            use_mesh_modifiers=False,
            use_triangles=True,
            path_mode="COPY",
            embed_textures=True,
            bake_anim=animated,
            bake_anim_use_all_bones=True,
            bake_anim_use_nla_strips=False,
            bake_anim_use_all_actions=False,
            bake_anim_force_startend_keying=True,
            bake_anim_step=1,
            bake_anim_simplify_factor=0,
        )

    export_fbx(OUT_DIR / "Vetto_MovimientosBase.fbx", False)
    for spec in CLIP_SPECS:
        activate(actions[spec.name])
        sc.frame_start = 1
        sc.frame_end = spec.frames + 1
        sc.frame_set(1)
        export_fbx(CLIPS_DIR / f"{spec.name}.fbx", True)
        clear_pose()

    assert digest(SRC_BLEND) == original_hash

    profile = ARCHETYPE_PROFILES[PROFILE_NAME]
    manifest = {
        "character": "Vetto",
        "step": 1,
        "scope": "Reusable miniboss base locomotion, mobility, and states (NO attacks)",
        "profile": {
            "name": profile.name,
            "speedScale": profile.speed_scale,
            "leanBias": profile.lean_bias,
            "crouchBias": profile.crouch_bias,
            "armSpread": profile.arm_spread,
            "aggression": profile.aggression,
        },
        "sourceBlend": str(SRC_BLEND.relative_to(ROOT)).replace("\\", "/"),
        "sourceSha256": original_hash,
        "fps": FPS,
        "bones": len(bones),
        "parents": tree,
        "fxAnchors": [name for name, _ in fx_anchors],
        "vertices": initial_stats[0],
        "triangles": initial_stats[1],
        "signatureAttacksReserved": [],
        "clips": {
            spec.name: {
                "category": spec.category,
                "priority": spec.priority,
                "looped": spec.looped,
                "frames": spec.frames + 1,
                "durationSeconds": round(spec.frames / FPS, 4),
                "events": [{"frame": fr, "name": ev} for fr, ev in spec.events],
                "sampleFrame": spec.sample_frame,
                "description": spec.description,
                "file": f"Animaciones/{spec.name}.fbx",
            }
            for spec in CLIP_SPECS
        },
    }
    (OUT_DIR / "MotionManifest.json").write_text(
        json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8"
    )
    print(f"OK Vetto MovimientosBase: {len(CLIP_SPECS)} clips, {initial_stats}", flush=True)


if __name__ == "__main__":
    main()
