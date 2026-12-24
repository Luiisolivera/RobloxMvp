"""Empaqueta Zabuza R15 (15 piezas + Weapon/Cleaver) y sus 3 clips en Motor6D JSON.

Fuentes (ninguna se modifica; se verifica SHA256 de Zabuza.blend):
- art/Bosses/Zabuza/Motion/Zabuza_HeavySpinSlash.blend (rig R6_17 + hueso Weapon + ataque 52 frames)
- art/Bosses/Zabuza/Motion/ZabuzaMotion.blend (acciones Walk_Agile y Run_Ninja)

Salida:
- art/Bosses/Zabuza/R15/ZabuzaR15MeshData.rbxmx (Folder `ZabuzaR15` -> ReplicatedStorage.GalleryModels.ZabuzaR15)
"""
from __future__ import annotations

import base64
import hashlib
import json
import math
import os
import struct
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path
from typing import Dict, List, Tuple

ROOT = Path(__file__).resolve().parents[1]
SRC_ORIG = ROOT / "art" / "Bosses" / "Zabuza" / "Zabuza.blend"
SRC_ATTACK = ROOT / "art" / "Bosses" / "Zabuza" / "Motion" / "Zabuza_HeavySpinSlash.blend"
SRC_SILENT = ROOT / "art" / "Bosses" / "Zabuza" / "Motion" / "Zabuza_SilentKill.blend"
SRC_PRISON = ROOT / "art" / "Bosses" / "Zabuza" / "Motion" / "Zabuza_WaterPrison.blend"
SRC_DRAGON = ROOT / "art" / "Bosses" / "Zabuza" / "Motion" / "Zabuza_WaterDragon.blend"
SRC_MOTION = ROOT / "art" / "Bosses" / "Zabuza" / "Motion" / "ZabuzaMotion.blend"
DEST_RBXMX = ROOT / "art" / "Bosses" / "Zabuza" / "R15" / "ZabuzaR15MeshData.rbxmx"

BONE_TO_PART: Dict[str, str] = {
    "Root": "LowerTorso",
    "Mantle": "LowerTorso",
    "Spine": "UpperTorso",
    "Head": "Head",
    "Mane": "Head",
    "UpperArm.L": "LeftUpperArm",
    "Forearm.L": "LeftLowerArm",
    "Hand.L": "LeftHand",
    "Thigh.L": "LeftUpperLeg",
    "Shin.L": "LeftLowerLeg",
    "Foot.L": "LeftFoot",
    "UpperArm.R": "RightUpperArm",
    "Forearm.R": "RightLowerArm",
    "Hand.R": "RightHand",
    "Thigh.R": "RightUpperLeg",
    "Shin.R": "RightLowerLeg",
    "Foot.R": "RightFoot",
    "Weapon": "Weapon",
}

PART_SPECS: List[Tuple[str, str, str, str]] = [
    ("LowerTorso", "HumanoidRootPart", "Root", "Root"),
    ("UpperTorso", "LowerTorso", "Waist", "Spine"),
    ("Head", "UpperTorso", "Neck", "Head"),
    ("LeftUpperArm", "UpperTorso", "LeftShoulder", "UpperArm.L"),
    ("LeftLowerArm", "LeftUpperArm", "LeftElbow", "Forearm.L"),
    ("LeftHand", "LeftLowerArm", "LeftWrist", "Hand.L"),
    ("LeftUpperLeg", "LowerTorso", "LeftHip", "Thigh.L"),
    ("LeftLowerLeg", "LeftUpperLeg", "LeftKnee", "Shin.L"),
    ("LeftFoot", "LeftLowerLeg", "LeftAnkle", "Foot.L"),
    ("RightUpperArm", "UpperTorso", "RightShoulder", "UpperArm.R"),
    ("RightLowerArm", "RightUpperArm", "RightElbow", "Forearm.R"),
    ("RightHand", "RightLowerArm", "RightWrist", "Hand.R"),
    ("RightUpperLeg", "LowerTorso", "RightHip", "Thigh.R"),
    ("RightLowerLeg", "RightUpperLeg", "RightKnee", "Shin.R"),
    ("RightFoot", "RightLowerLeg", "RightAnkle", "Foot.R"),
    ("Weapon", "RightHand", "WeaponGrip", "Weapon"),
]


def sha256_file(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def compact_num(v: float, ndigits: int = 3) -> float | int:
    r = round(float(v), ndigits)
    if abs(r) < 1e-4:
        return 0
    if r == int(r):
        return int(r)
    return r


def extract_in_blender(work_dir: Path) -> None:
    import bpy
    import numpy as np
    from mathutils import Quaternion, Vector

    rig = bpy.data.objects["R6_17"]
    # Importar acciones Walk_Agile y Run_Ninja desde ZabuzaMotion.blend y Zabuza_SilentKill en memoria
    with bpy.data.libraries.load(str(SRC_MOTION), link=False) as (data_from, data_to):
        wanted = [n for n in ("Walk_Agile", "Run_Ninja") if n in data_from.actions]
        data_to.actions = wanted
    if SRC_SILENT.is_file():
        with bpy.data.libraries.load(str(SRC_SILENT), link=False) as (data_from, data_to):
            if "Zabuza_SilentKill" in data_from.actions:
                data_to.actions = ["Zabuza_SilentKill"]
    if SRC_PRISON.is_file():
        with bpy.data.libraries.load(str(SRC_PRISON), link=False) as (data_from, data_to):
            if "Zabuza_WaterPrison" in data_from.actions:
                data_to.actions = ["Zabuza_WaterPrison"]
    if SRC_DRAGON.is_file():
        with bpy.data.libraries.load(str(SRC_DRAGON), link=False) as (data_from, data_to):
            if "Zabuza_WaterDragon" in data_from.actions:
                data_to.actions = ["Zabuza_WaterDragon"]
    print("LOADED_ACTIONS:", [a.name for a in bpy.data.actions], flush=True)

    # Pose de reposo limpia para extraer geometría segmentada y pivotes exactos
    rig.animation_data_create()
    rig.animation_data.action = None
    for pb in rig.pose.bones:
        pb.location = Vector((0.0, 0.0, 0.0))
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
        pb.scale = Vector((1.0, 1.0, 1.0))
    bpy.context.scene.frame_set(0)
    bpy.context.view_layer.update()

    part_tris: Dict[str, List[List[Tuple[float, float, float, float, float]]]] = {p[0]: [] for p in PART_SPECS}
    images = set()

    for obj in bpy.context.scene.objects:
        if obj.type != "MESH" or obj.hide_render:
            continue
        me = obj.data
        me.calc_loop_triangles()
        mw = obj.matrix_world
        vg_names = [g.name for g in obj.vertex_groups]

        for mat in me.materials:
            if mat and mat.use_nodes:
                for node in mat.node_tree.nodes:
                    if node.type == "TEX_IMAGE" and node.image is not None:
                        images.add(node.image)

        uv_layer = me.uv_layers.active
        for tri in me.loop_triangles:
            scores: Dict[str, float] = {}
            row: List[Tuple[float, float, float, float, float]] = []
            for loop_idx in tri.loops:
                loop = me.loops[loop_idx]
                vert = me.vertices[loop.vertex_index]
                p = mw @ vert.co
                u, v = uv_layer.data[loop_idx].uv if uv_layer else (0.0, 0.0)
                row.append((float(p.x), float(p.z), float(-p.y), float(u), float(1.0 - v)))
                for g in vert.groups:
                    bname = vg_names[g.group]
                    pname = BONE_TO_PART.get(bname)
                    if pname:
                        scores[pname] = scores.get(pname, 0.0) + float(g.weight)
            if obj.name == "Cleaver":
                target = "Weapon"
            elif scores:
                target = max(scores.items(), key=lambda kv: kv[1])[0]
            else:
                target = "UpperTorso"
            part_tris[target].append(row)

    missing = [p[0] for p in PART_SPECS if not part_tris[p[0]]]
    if missing:
        raise RuntimeError(f"Piezas sin triángulos: {missing}")

    if len(images) != 1:
        raise RuntimeError(f"Se esperaba exactamente 1 atlas, encontrados: {[i.name for i in images]}")
    image = next(iter(images))
    assert tuple(image.size) == (1024, 1024), f"Atlas inesperado: {tuple(image.size)}"
    rgba = np.empty(1024 * 1024 * 4, dtype=np.float32)
    image.pixels.foreach_get(rgba)
    rgba = rgba.reshape(1024, 1024, 4)[::-1]
    # Misma conversión de pack_r6_gallery.py (byte_srgb=False para atlas lineales de Blender)
    if image.colorspace_settings.name == "sRGB":
        rgba = np.where(rgba < 0.0031308, rgba * 12.92, 1.055 * np.power(np.clip(rgba, 0.0, 1.0), 1.0 / 2.4) - 0.055)
    np.rint(np.clip(rgba, 0.0, 1.0) * 255.0).astype(np.uint8).tofile(work_dir / "atlas")

    # Escala y centro basados en el cuerpo (sin Cleaver) para que el pivote quede en la cadera real
    body_pts = np.asarray(
        [pt[:3] for pname in part_tris if pname != "Weapon" for tri in part_tris[pname] for pt in tri],
        dtype=np.float64,
    )
    lo = body_pts.min(axis=0)
    hi = body_pts.max(axis=0)
    center = np.array([(hi[0] + lo[0]) / 2.0, lo[1], (hi[2] + lo[2]) / 2.0], dtype=np.float64)
    scale = float(9.0 / (hi[1] - lo[1]))
    print(f"BOUNDS(body): lo={lo.round(3).tolist()} hi={hi.round(3).tolist()} scale={scale:.6f}", flush=True)

    # Construir mallas en lotes <= 5400 triángulos por pieza
    mapping: List[str] = []
    batches: List[int] = []
    chunks: List[np.ndarray] = []
    for pname, _, _, _ in PART_SPECS:
        arr = np.asarray(part_tris[pname], dtype="<f4")
        arr[:, :, :3] -= center.astype(np.float32)
        arr[:, :, :3] *= np.float32(scale)
        area = np.linalg.norm(
            np.cross(arr[:, 1, :3] - arr[:, 0, :3], arr[:, 2, :3] - arr[:, 0, :3]),
            axis=1,
        )
        arr = arr[area > 1e-8]
        if len(arr) == 0:
            raise RuntimeError(f"Pieza {pname} quedó vacía tras filtrar triángulos degenerados")
        for start in range(0, len(arr), 5400):
            sl = arr[start : start + 5400]
            chunks.append(sl)
            batches.append(len(sl))
            mapping.append(pname)
        print(f"  PART {pname}: {len(arr)} tris", flush=True)

    all_data = np.concatenate(chunks, axis=0)
    assert np.isfinite(all_data).all()
    assert (all_data[:, :, 3:] >= -1e-4).all() and (all_data[:, :, 3:] <= 1.0001).all()
    all_data[:, :, 3:] = np.clip(all_data[:, :, 3:], 0.0, 1.0)
    all_data.tofile(work_dir / "triangles")

    # Metadatos R15 (pivotes exactos en espacio Roblox escalado)
    meta = []
    for pname, parent_name, motor_name, src_bone in PART_SPECS:
        x, y, z = rig.data.bones[src_bone].head_local
        pivot = (np.array([x, z, -y], dtype=np.float64) - center) * scale
        meta.append([pname, parent_name, motor_name, *[round(float(v), 5) for v in pivot]])

    # Precalcular orientación de acarreo de espada en Walk_Agile / Run_Ninja
    # (espada hacia atrás-derecha desde Hand.R para que se vea natural al caminar/correr)
    def carry_weapon_local_q(yaw_deg: float, pitch_deg: float) -> Quaternion:
        # Delta en espacio mundo sobre la pose neutra de Weapon (-Y adelante)
        world_delta = (
            Quaternion((0.0, 0.0, 1.0), math.radians(yaw_deg))
            @ Quaternion((1.0, 0.0, 0.0), math.radians(pitch_deg))
        ).normalized()
        hand_basis = rig.data.bones["Hand.R"].matrix_local.to_quaternion()
        weapon_basis = rig.data.bones["Weapon"].matrix_local.to_quaternion()
        hand_pose_delta = (
            hand_basis @ rig.pose.bones["Hand.R"].rotation_quaternion @ hand_basis.inverted()
        )
        # Cancelar rotación rara del brazo para dejar la hoja siempre inclinada atrás-abajo
        rel_delta = (hand_pose_delta.inverted() @ world_delta).normalized()
        return weapon_basis.inverted() @ rel_delta @ weapon_basis

    def encode_json(obj: object) -> str:
        return json.dumps(obj, separators=(",", ":"))

    data: Dict[str, str] = {
        "R15": encode_json(meta),
        "Parts": encode_json(mapping),
    }

    clip_defs = [
        ("Walk_Agile", "Walk_Agile", 1, 40, (-135.0, -28.0)),
        ("Run_Ninja", "Run_Ninja", 1, 24, (-152.0, -18.0)),
        ("HeavySpinSlash", "Zabuza_HeavySpinSlash", 0, 51, None),
        ("SilentKill", "Zabuza_SilentKill", 0, 43, None),
        ("WaterPrison", "Zabuza_WaterPrison", 0, 35, None),
        ("WaterDragon", "Zabuza_WaterDragon", 0, 42, None),
    ]
    for out_name, action_name, f_start, f_end, carry in clip_defs:
        action = bpy.data.actions[action_name]
        rig.animation_data.action = action
        if len(action.slots) > 0:
            rig.animation_data.action_slot = action.slots[0]
        frames = []
        for fr in range(f_start, f_end + 1):
            bpy.context.scene.frame_set(fr)
            bpy.context.view_layer.update()
            row = []
            for pname, _, _, src_bone in PART_SPECS:
                pbone = rig.pose.bones[src_bone]
                basis = pbone.bone.matrix_local.to_quaternion()
                if pname == "Weapon" and carry is not None:
                    # Orientación de acarreo estable en Walk/Run
                    q_loc = carry_weapon_local_q(carry[0], carry[1])
                    q = basis @ q_loc @ basis.inverted()
                    p = Vector((0.0, 0.0, 0.0))
                else:
                    q = basis @ pbone.rotation_quaternion @ basis.inverted()
                    p = (basis @ pbone.location) * scale
                # Garantizar hemisferio válido y cero NaN
                vals = [
                    compact_num(-p.x, 3),
                    compact_num(p.z, 3),
                    compact_num(p.y, 3),
                    compact_num(-q.x, 4),
                    compact_num(q.z, 4),
                    compact_num(q.y, 4),
                    compact_num(q.w, 4),
                ]
                if not all(math.isfinite(float(v)) for v in vals):
                    raise RuntimeError(f"Valor no finito en {out_name} F{fr} {pname}: {vals}")
                row.append(vals)
            frames.append(row)
        encoded = encode_json(frames)
        print(f"  CLIP {out_name}: {len(frames)} frames, {len(encoded)} bytes", flush=True)
        if len(encoded) >= 88000:
            # Redondear un poco más para respetar el límite StringValue
            frames_compact = [[
                [compact_num(v, 2) if k < 3 else compact_num(v, 3) for k, v in enumerate(vals)]
                for vals in row
            ] for row in frames]
            encoded = encode_json(frames_compact)
            print(f"    (compactado a {len(encoded)} bytes)", flush=True)
        assert len(encoded) < 88000, f"Clip {out_name} excede 88000 bytes ({len(encoded)})"
        data[out_name] = encoded

    (work_dir / "meta.json").write_text(encode_json([batches, data]), encoding="utf-8")


def package_rbxmx(work_dir: Path, dest: Path) -> None:
    from compression import zstd

    batches, data = json.loads((work_dir / "meta.json").read_text(encoding="utf-8"))
    doc = ET.Element("roblox", version="4")

    def item(parent: ET.Element, kind: str, key: str, value: object = None) -> ET.Element:
        ref = f"RBXZABUZAR15_{len(list(doc.iter('Item')))}"
        obj = ET.SubElement(parent, "Item", {"class": kind, "referent": ref})
        props = ET.SubElement(obj, "Properties")
        ET.SubElement(props, "string", name="Name").text = key
        if value is not None:
            ET.SubElement(props, "int64" if kind == "IntValue" else "string", name="Value").text = str(value)
        return obj

    folder = item(doc, "Folder", "ZabuzaR15")

    def encode_bin(key: str, raw: bytes) -> None:
        encoded = base64.b64encode(zstd.compress(raw, level=14)).decode("ascii")
        assert zstd.decompress(base64.b64decode(encoded)) == raw
        chunks = [encoded[i : i + 88000] for i in range(0, len(encoded), 88000)]
        for i, chunk in enumerate(chunks):
            item(folder, "StringValue", f"{key}_{i}", chunk)
        item(folder, "IntValue", key + "Count", len(chunks))

    encode_bin("Atlas", (work_dir / "atlas").read_bytes())
    raw_tris = (work_dir / "triangles").read_bytes()
    assert sum(batches) * 60 == len(raw_tris), "Conteo de triángulos inconsistente"

    start = 0
    for batch_idx, count in enumerate(batches):
        raw = raw_tris[start : start + count * 60]
        start += count * 60
        points: Dict[bytes, int] = {}
        indices = [points.setdefault(raw[i : i + 20], len(points)) for i in range(0, len(raw), 20)]
        assert len(indices) % 3 == 0 and len(points) < 60000
        encode_bin(
            f"Mesh{batch_idx}",
            struct.pack("<II", len(points), len(indices)) + b"".join(points) + struct.pack(f"<{len(indices)}I", *indices),
        )

    item(folder, "IntValue", "MeshCount", len(batches))
    for key, val in data.items():
        assert len(val) < 88000, f"StringValue {key} demasiado grande: {len(val)}"
        item(folder, "StringValue", key, val)

    dest.parent.mkdir(parents=True, exist_ok=True)
    ET.ElementTree(doc).write(dest, encoding="utf-8")
    print(f"PACKAGED: {dest} ({len(batches)} meshes, {dest.stat().st_size} bytes)", flush=True)


def main() -> None:
    if "--" in sys.argv:
        extract_in_blender(Path(sys.argv[-1]))
        return

    src_sha = sha256_file(SRC_ORIG)
    print(f"SRC_ORIG SHA256={src_sha}", flush=True)
    blender = os.getenv("BLENDER_EXE", r"C:\Program Files\Blender Foundation\Blender 5.3\blender.exe")
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        subprocess.run(
            [blender, "-b", "--factory-startup", str(SRC_ATTACK), "--python-exit-code", "1", "-P", __file__, "--", tmp],
            check=True,
        )
        package_rbxmx(work, DEST_RBXMX)

    end_sha = sha256_file(SRC_ORIG)
    if end_sha != src_sha:
        raise RuntimeError(f"ALERTA: SHA256 de {SRC_ORIG} cambió ({src_sha} -> {end_sha})")
    print("SHA256_OK: Zabuza.blend intacto.", flush=True)


if __name__ == "__main__":
    main()
