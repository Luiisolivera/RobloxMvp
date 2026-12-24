"""Genera el cuarto ataque firma de Zabuza (`Zabuza_WaterDragon` / Dragón de Agua, 30 FPS).

Mantiene intacta la estructura original de Zabuza (sin agregar dedos ni alterar mallas)
y conserva la Kubikiribōchō (`Cleaver`) exactamente acoplada en la espalda sobre `BackMount`
durante los 43 frames (F0..F42, 1.40 s):
- F0  (0.00 s): Manos juntas frente al pecho, piernas separadas en postura shinobi.
- F6  (0.20 s, marker `Seal1`): Primer sello (cambio de posición y giro de muñecas).
- F12 (0.40 s, marker `Seal2`): Segundo sello (inversión de altura y giro de muñecas).
- F18 (0.60 s, marker `ChargeBack`): Lleva el brazo derecho hacia atrás preparando el lanzamiento.
- F27 (0.90 s, marker `DragonLaunch`): Extiende el brazo derecho al frente e inclina el torso.
- F31 (1.03 s): Breve follow-through para lectura clara en cámara isométrica.
- F42 (1.40 s, marker `RecoverEnd`): Vuelve a la postura normal erguida.
"""
from __future__ import annotations

import sys
from pathlib import Path
from typing import Dict

import bpy
import numpy as np
from mathutils import Quaternion, Vector

TOOLS_DIR = Path(__file__).resolve().parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

from generate_zabuza_attack import (  # noqa: E402
    FPS,
    OUT_DIR,
    SRC_BLEND,
    aim_bone_world_q,
    clamp,
    compute_foot_min_z,
    euler_world_q,
    eval_curve,
    orient_and_rebind_cleaver,
    sha256_file,
    solve_two_bone_ik_world,
)
from generate_zabuza_water_prison import compute_exact_back_transform  # noqa: E402

FRAME_START = 0
FRAME_END = 42
ACTION_NAME = "Zabuza_WaterDragon"
OUT_BLEND = OUT_DIR / "Zabuza_WaterDragon.blend"
OUT_FBX = OUT_DIR / "Animaciones" / "Zabuza_WaterDragon.fbx"


def build_water_dragon_pose(frame: int) -> Dict[str, object]:
    """Evalúa la pose exacta de la secuencia Dragón de Agua (0.0 s -> 1.4 s)."""
    f = float(frame)

    # Desplazamiento frontal corto al lanzar (F27) y retorno a origen (F42)
    root_y = float(
        eval_curve(
            f,
            [
                (0, 0.0, "lin"),
                (6, 0.0, "io3"),
                (12, 0.05, "io3"),
                (18, 0.30, "io3"),     # Retroceso sutil al cargar el brazo derecho atrás
                (27, -1.45, "out3"),   # Paso frontal de impulso al lanzar
                (32, -1.42, "io3"),    # Follow-through extendido para lectura clara
                (42, 0.0, "io3"),      # Vuelve a postura normal
            ],
        )
    )

    root_z_off = float(
        eval_curve(
            f,
            [
                (0, -0.18, "lin"),
                (6, -0.28, "io3"),     # Baja centro de gravedad en primer sello
                (12, -0.34, "io3"),    # Más firme en segundo sello
                (18, -0.30, "io3"),    # Carga atrás
                (27, -0.42, "out3"),   # Postura baja e inclinada al lanzar
                (32, -0.40, "io3"),
                (42, 0.0, "io3"),
            ],
        )
    )

    # Rotación de cadera y torso (yaw < 0 lleva hombro derecho atrás; yaw > 0 lo adelanta)
    root_yaw = float(
        eval_curve(
            f,
            [
                (0, 0.0, "lin"),
                (6, 0.0, "io3"),
                (12, 0.0, "io3"),
                (18, -16.0, "io3"),
                (27, 8.0, "out3"),
                (32, 8.0, "io3"),
                (42, 0.0, "io3"),
            ],
        )
    )
    spine_yaw = float(
        eval_curve(
            f,
            [
                (0, 0.0, "lin"),
                (6, -3.0, "io3"),
                (12, 3.0, "io3"),
                (18, -28.0, "io3"),
                (27, 14.0, "out3"),
                (32, 13.0, "io3"),
                (42, 0.0, "io3"),
            ],
        )
    )

    # Inclinación del torso hacia adelante (pitch > 0 inclina al frente)
    root_pitch = float(
        eval_curve(
            f,
            [
                (0, 2.0, "lin"),
                (6, 3.0, "io3"),
                (12, 4.0, "io3"),
                (18, 3.0, "io3"),
                (27, 10.0, "out3"),
                (32, 9.0, "io3"),
                (42, 0.0, "io3"),
            ],
        )
    )
    spine_pitch = float(
        eval_curve(
            f,
            [
                (0, 4.0, "lin"),
                (6, 5.0, "io3"),
                (12, 7.0, "io3"),
                (18, 5.0, "io3"),
                (27, 18.0, "out3"),
                (32, 16.0, "io3"),
                (42, 0.0, "io3"),
            ],
        )
    )

    # Cabeza compensada para mirar siempre al objetivo frontal
    head_yaw = clamp(-(root_yaw + spine_yaw) * 0.92, -38.0, 38.0)
    head_pitch = clamp(-(root_pitch + spine_pitch) * 0.78, -26.0, 10.0)

    # Apertura lateral de piernas (en Blender con +Z arriba, +X izquierda y hueso hacia -Z:
    # ry < 0 abre Thigh.L hacia +X; ry > 0 abre Thigh.R hacia -X).
    thigh_l_y = float(
        eval_curve(
            f,
            [
                (0, -14.0, "lin"),
                (6, -15.0, "io3"),
                (12, -16.0, "io3"),
                (18, -14.0, "io3"),
                (27, -10.0, "out3"),
                (32, -10.0, "io3"),
                (42, -3.0, "io3"),
            ],
        )
    )
    thigh_r_y = -thigh_l_y

    thigh_l_z = float(
        eval_curve(
            f,
            [
                (0, 10.0, "lin"),
                (12, 12.0, "io3"),
                (18, 10.0, "io3"),
                (27, 6.0, "out3"),
                (42, 2.0, "io3"),
            ],
        )
    )
    thigh_r_z = -thigh_l_z

    # Flexión antero-posterior (thigh_x < 0 adelante, shin_x >= 0 rodilla flexionada atrás)
    thigh_l_x = float(
        eval_curve(
            f,
            [
                (0, -14.0, "lin"),
                (6, -18.0, "io3"),
                (12, -20.0, "io3"),
                (18, -18.0, "io3"),
                (27, -28.0, "out3"),   # Pierna izquierda adelantada cargando el peso
                (32, -27.0, "io3"),
                (42, -4.0, "io3"),
            ],
        )
    )
    shin_l_x = float(
        eval_curve(
            f,
            [
                (0, 18.0, "lin"),
                (6, 24.0, "io3"),
                (12, 26.0, "io3"),
                (18, 22.0, "io3"),
                (27, 36.0, "out3"),
                (32, 35.0, "io3"),
                (42, 6.0, "io3"),
            ],
        )
    )
    thigh_r_x = float(
        eval_curve(
            f,
            [
                (0, -12.0, "lin"),
                (6, -16.0, "io3"),
                (12, -18.0, "io3"),
                (18, 10.0, "io3"),     # Peso atrás al preparar brazo derecho
                (27, 18.0, "out3"),    # Pierna derecha extendida atrás
                (32, 17.0, "io3"),
                (42, 3.0, "io3"),
            ],
        )
    )
    shin_r_x = float(
        eval_curve(
            f,
            [
                (0, 16.0, "lin"),
                (6, 22.0, "io3"),
                (12, 24.0, "io3"),
                (18, 22.0, "io3"),
                (27, 22.0, "out3"),
                (32, 21.0, "io3"),
                (42, 5.0, "io3"),
            ],
        )
    )

    foot_l_x = clamp(-(root_pitch + thigh_l_x + shin_l_x), -38.0, 38.0)
    foot_r_x = clamp(-(root_pitch + thigh_r_x + shin_r_x), -38.0, 38.0)
    foot_l_y = clamp(-thigh_l_y * 0.85, -20.0, 20.0)
    foot_r_y = clamp(-thigh_r_y * 0.85, -20.0, 20.0)

    # Objetivos de manos relativos al centro del pecho (Spine + (0, 0, 1.43))
    # Convención Blender: -X derecha, +X izquierda, -Y frente, +Y atrás, +Z arriba
    hand_r_rel: Vector = eval_curve(
        f,
        [
            (0, Vector((-0.68, -2.25, 0.05)), "lin"),    # Manos juntas frente al pecho (sin tapar la cara)
            (6, Vector((-0.58, -2.42, 0.34)), "io3"),    # Sello 1: derecha sube y avanza
            (12, Vector((-0.58, -2.18, -0.22)), "io3"),  # Sello 2: derecha baja y retrocede levemente
            (18, Vector((-2.78, 1.48, 0.20)), "io3"),    # Brazo derecho claramente atrás
            (27, Vector((-1.88, -3.55, 1.48)), "out3"),  # Brazo derecho horizontal a la altura del hombro
            (32, Vector((-1.88, -3.50, 1.46)), "io3"),   # Follow-through extendido
            (42, Vector((-2.35, -0.55, -1.35)), "io3"),  # Postura normal
        ],
    )  # type: ignore[assignment]

    hand_l_rel: Vector = eval_curve(
        f,
        [
            (0, Vector((0.68, -2.25, 0.05)), "lin"),     # Manos juntas frente al pecho
            (6, Vector((0.58, -2.18, -0.22)), "io3"),    # Sello 1: izquierda baja
            (12, Vector((0.58, -2.42, 0.34)), "io3"),    # Sello 2: izquierda sube y avanza
            (18, Vector((2.28, -1.55, 0.05)), "io3"),    # Guardia frontal izquierda
            (27, Vector((2.48, 1.10, -0.35)), "out3"),   # Contrapeso atrás-izquierda
            (32, Vector((2.45, 1.02, -0.40)), "io3"),
            (42, Vector((2.45, -0.45, -1.35)), "io3"),   # Postura normal
        ],
    )  # type: ignore[assignment]

    # Rotaciones de muñeca suaves (±10° máx.) para mantener el bloque sólido dentro del antebrazo
    hand_r_rx = float(
        eval_curve(
            f,
            [
                (0, 0.0, "lin"),
                (6, -10.0, "io3"),
                (12, 10.0, "io3"),
                (18, 0.0, "io3"),
                (27, 0.0, "out3"),
                (42, 0.0, "io3"),
            ],
        )
    )
    hand_r_ry = float(
        eval_curve(
            f,
            [
                (0, 0.0, "lin"),
                (6, 8.0, "io3"),
                (12, -8.0, "io3"),
                (18, 0.0, "io3"),
                (27, 0.0, "out3"),
                (42, 0.0, "io3"),
            ],
        )
    )
    hand_l_rx = float(
        eval_curve(
            f,
            [
                (0, 0.0, "lin"),
                (6, 10.0, "io3"),
                (12, -10.0, "io3"),
                (18, 0.0, "io3"),
                (27, 0.0, "out3"),
                (42, 0.0, "io3"),
            ],
        )
    )
    hand_l_ry = float(
        eval_curve(
            f,
            [
                (0, 0.0, "lin"),
                (6, -8.0, "io3"),
                (12, 8.0, "io3"),
                (18, 0.0, "io3"),
                (27, 0.0, "out3"),
                (42, 0.0, "io3"),
            ],
        )
    )

    # Flexión mínima de IK: sellos compactos pero limpios; brazo derecho casi recto en lanzamiento (F27)
    min_ratio_r = float(
        eval_curve(
            f,
            [
                (0, 0.62, "lin"),
                (12, 0.62, "io3"),
                (18, 0.78, "io3"),
                (27, 0.94, "out3"),
                (32, 0.94, "io3"),
                (42, 0.78, "io3"),
            ],
        )
    )
    min_ratio_l = float(
        eval_curve(
            f,
            [
                (0, 0.62, "lin"),
                (12, 0.62, "io3"),
                (18, 0.74, "io3"),
                (27, 0.80, "out3"),
                (42, 0.78, "io3"),
            ],
        )
    )

    # Poles de codo abiertos hacia abajo-afuera para que los hombros no suban hacia la cara
    pole_r_vec: Vector = eval_curve(
        f,
        [
            (0, Vector((-0.85, 0.25, -0.70)), "lin"),
            (12, Vector((-0.85, 0.25, -0.70)), "io3"),
            (18, Vector((-0.85, 0.45, -0.55)), "io3"),
            (27, Vector((-0.75, 0.20, -0.58)), "out3"),
            (42, Vector((-0.85, 0.35, -0.50)), "io3"),
        ],
    )  # type: ignore[assignment]
    pole_l_vec: Vector = eval_curve(
        f,
        [
            (0, Vector((0.85, 0.25, -0.70)), "lin"),
            (12, Vector((0.85, 0.25, -0.70)), "io3"),
            (18, Vector((0.88, 0.35, -0.55)), "io3"),
            (27, Vector((0.85, 0.45, -0.55)), "out3"),
            (42, Vector((0.85, 0.45, -0.45)), "io3"),
        ],
    )  # type: ignore[assignment]

    # Movimiento secundario de faldón/cabello
    mantle_x = float(
        eval_curve(
            f,
            [
                (0, 0.0, "lin"),
                (6, -6.0, "io3"),
                (12, -10.0, "io3"),
                (18, 8.0, "io3"),
                (27, -24.0, "out3"),
                (32, -18.0, "io3"),
                (42, 0.0, "io3"),
            ],
        )
    )

    return {
        "root_loc": Vector((0.0, root_y, root_z_off)),
        "root_q": euler_world_q(root_pitch, 0.0, root_yaw),
        "spine_q": euler_world_q(spine_pitch, 0.0, spine_yaw),
        "head_q": euler_world_q(head_pitch, 0.0, head_yaw),
        "thigh_l_q": euler_world_q(thigh_l_x, thigh_l_y, thigh_l_z),
        "shin_l_q": euler_world_q(shin_l_x, 0.0, 0.0),
        "foot_l_q": euler_world_q(foot_l_x, foot_l_y, 0.0),
        "thigh_r_q": euler_world_q(thigh_r_x, thigh_r_y, thigh_r_z),
        "shin_r_q": euler_world_q(shin_r_x, 0.0, 0.0),
        "foot_r_q": euler_world_q(foot_r_x, foot_r_y, 0.0),
        "hand_r_rel": hand_r_rel,
        "hand_l_rel": hand_l_rel,
        "hand_r_extra_q": euler_world_q(hand_r_rx, hand_r_ry, 0.0),
        "hand_l_extra_q": euler_world_q(hand_l_rx, hand_l_ry, 0.0),
        "min_ratio_r": min_ratio_r,
        "min_ratio_l": min_ratio_l,
        "pole_r_vec": pole_r_vec,
        "pole_l_vec": pole_l_vec,
        "mantle_q": euler_world_q(mantle_x, -spine_yaw * 0.25, 0.0),
        "mane_q": euler_world_q(mantle_x * 0.55, -spine_yaw * 0.20, 0.0),
    }


def main() -> None:
    if not SRC_BLEND.is_file():
        raise FileNotFoundError(f"No se encontró {SRC_BLEND}")
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    OUT_FBX.parent.mkdir(parents=True, exist_ok=True)

    src_sha = sha256_file(SRC_BLEND)
    print(f"SRC: {SRC_BLEND} (SHA256={src_sha})", flush=True)

    bpy.ops.wm.open_mainfile(filepath=str(SRC_BLEND))
    bpy.context.preferences.filepaths.save_version = 0

    sc = bpy.context.scene
    sc.render.fps = FPS
    sc.render.fps_base = 1
    sc.frame_start = FRAME_START
    sc.frame_end = FRAME_END

    rig = bpy.data.objects["R6_17"]
    cleaver = bpy.data.objects["Cleaver"]

    # Capturar la posición EXACTA de Cleaver en la espalda ANTES de vincularla al hueso Weapon
    orig_mw = cleaver.matrix_world.copy()
    orig_verts_w = np.array([[*(orig_mw @ v.co)] for v in cleaver.data.vertices], dtype=np.float64)
    orig_center = Vector(orig_verts_w.mean(axis=0).tolist())

    orient_and_rebind_cleaver(rig)

    reb_mw = cleaver.matrix_world.copy()
    reb_verts_w = np.array([[*(reb_mw @ v.co)] for v in cleaver.data.vertices], dtype=np.float64)
    back_delta_q, back_weapon_head_rest = compute_exact_back_transform(orig_verts_w, reb_verts_w)

    bones = rig.data.bones
    pb = rig.pose.bones
    basis = {b.name: b.matrix_local.to_quaternion() for b in bones}
    rest_dirs = {b.name: (b.tail_local - b.head_local).normalized() for b in bones}
    rest_ups = {b.name: b.z_axis.normalized() for b in bones}
    spine_head_rest = bones["Spine"].head_local.copy()
    weapon_head_rest = bones["Weapon"].head_local.copy()
    hand_r_rest_inv = bones["Hand.R"].matrix_local.inverted()
    weapon_local_offset_in_hand = hand_r_rest_inv @ weapon_head_rest

    len_ua_r = (bones["UpperArm.R"].tail_local - bones["UpperArm.R"].head_local).length
    len_fa_r = (bones["Forearm.R"].tail_local - bones["Forearm.R"].head_local).length
    len_ua_l = (bones["UpperArm.L"].tail_local - bones["UpperArm.L"].head_local).length
    len_fa_l = (bones["Forearm.L"].tail_local - bones["Forearm.L"].head_local).length
    foot_objs = [o for o in (bpy.data.objects.get("Sandal.L"), bpy.data.objects.get("Sandal.R")) if o]

    def set_bone_world_q(
        name: str,
        world_delta_q: Quaternion,
        prev_local: Dict[str, Quaternion],
        world_deltas: Dict[str, Quaternion],
    ) -> Quaternion:
        parent = bones[name].parent
        if parent is not None and parent.name in world_deltas:
            rel_delta = (world_deltas[parent.name].inverted() @ world_delta_q).normalized()
        else:
            rel_delta = world_delta_q.normalized()
        local_q = (basis[name].inverted() @ rel_delta @ basis[name]).normalized()
        if name in prev_local and local_q.dot(prev_local[name]) < 0.0:
            local_q = -local_q
        pb[name].rotation_mode = "QUATERNION"
        pb[name].rotation_quaternion = local_q
        prev_local[name] = local_q
        world_deltas[name] = world_delta_q.normalized()
        return local_q

    rig.animation_data_create()
    action = bpy.data.actions.new(name=ACTION_NAME)
    rig.animation_data.action = action
    for b in pb:
        b.rotation_mode = "QUATERNION"
        b.location = Vector((0.0, 0.0, 0.0))
        b.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))

    prev_local: Dict[str, Quaternion] = {}
    prev_arm_dir: Dict[str, Vector] = {}
    prev_arm_q: Dict[str, Quaternion] = {}

    def solve_arm_q(bone_name: str, target_dir: Vector, pole_dir: Vector) -> Quaternion:
        td = target_dir.normalized()
        if bone_name not in prev_arm_q:
            q = aim_bone_world_q(rest_dirs[bone_name], td, rest_ups[bone_name], pole_dir)
        else:
            q_step = prev_arm_dir[bone_name].rotation_difference(td)
            q = (q_step @ prev_arm_q[bone_name]).normalized()
        prev_arm_dir[bone_name] = td
        prev_arm_q[bone_name] = q
        return q

    for frame in range(FRAME_START, FRAME_END + 1):
        sc.frame_set(frame)
        st = build_water_dragon_pose(frame)
        wd: Dict[str, Quaternion] = {}

        root_q: Quaternion = st["root_q"]  # type: ignore[assignment]
        spine_world_q = (root_q @ st["spine_q"]).normalized()  # type: ignore[operator]
        root_loc_w: Vector = st["root_loc"]  # type: ignore[assignment]

        pb["Root"].location = basis["Root"].inverted() @ root_loc_w
        set_bone_world_q("Root", root_q, prev_local, wd)
        set_bone_world_q("Spine", spine_world_q, prev_local, wd)
        head_world_q = (spine_world_q @ st["head_q"]).normalized()  # type: ignore[operator]
        set_bone_world_q("Head", head_world_q, prev_local, wd)
        set_bone_world_q("Mantle", (root_q @ st["mantle_q"]).normalized(), prev_local, wd)  # type: ignore[operator]
        set_bone_world_q("Mane", (head_world_q @ st["mane_q"]).normalized(), prev_local, wd)  # type: ignore[operator]

        for side in ("L", "R"):
            s = side.lower()
            tq = (root_q @ st[f"thigh_{s}_q"]).normalized()  # type: ignore[operator]
            sq = (tq @ st[f"shin_{s}_q"]).normalized()  # type: ignore[operator]
            fq = (sq @ st[f"foot_{s}_q"]).normalized()  # type: ignore[operator]
            set_bone_world_q(f"Thigh.{side}", tq, prev_local, wd)
            set_bone_world_q(f"Shin.{side}", sq, prev_local, wd)
            set_bone_world_q(f"Foot.{side}", fq, prev_local, wd)

        bpy.context.view_layer.update()

        spine_head_w = rig.matrix_world @ pb["Spine"].head
        shoulder_r_w = rig.matrix_world @ pb["UpperArm.R"].head
        shoulder_l_w = rig.matrix_world @ pb["UpperArm.L"].head
        chest_offset_w = spine_world_q @ Vector((0.0, 0.0, 1.43))

        hand_r_target_w = spine_head_w + chest_offset_w + (spine_world_q @ st["hand_r_rel"])  # type: ignore[operator]
        hand_l_target_w = spine_head_w + chest_offset_w + (spine_world_q @ st["hand_l_rel"])  # type: ignore[operator]

        pole_r_w = spine_world_q @ st["pole_r_vec"]  # type: ignore[operator]
        elbow_r_w, hand_r_w = solve_two_bone_ik_world(
            shoulder_r_w,
            hand_r_target_w,
            len_ua_r,
            len_fa_r,
            pole_r_w,
            min_ratio=float(st["min_ratio_r"]),
        )
        ua_r_dir = (elbow_r_w - shoulder_r_w).normalized()
        fa_r_dir = (hand_r_w - elbow_r_w).normalized()
        ua_r_q = solve_arm_q("UpperArm.R", ua_r_dir, pole_r_w)
        fa_r_q = (ua_r_dir.rotation_difference(fa_r_dir) @ ua_r_q).normalized()
        hand_r_extra_w = (spine_world_q @ st["hand_r_extra_q"] @ spine_world_q.inverted()).normalized()  # type: ignore[operator]
        hand_r_q = (hand_r_extra_w @ fa_r_q).normalized()
        set_bone_world_q("UpperArm.R", ua_r_q, prev_local, wd)
        set_bone_world_q("Forearm.R", fa_r_q, prev_local, wd)
        set_bone_world_q("Hand.R", hand_r_q, prev_local, wd)

        pole_l_w = spine_world_q @ st["pole_l_vec"]  # type: ignore[operator]
        elbow_l_w, hand_l_w = solve_two_bone_ik_world(
            shoulder_l_w,
            hand_l_target_w,
            len_ua_l,
            len_fa_l,
            pole_l_w,
            min_ratio=float(st["min_ratio_l"]),
        )
        ua_l_dir = (elbow_l_w - shoulder_l_w).normalized()
        fa_l_dir = (hand_l_w - elbow_l_w).normalized()
        ua_l_q = solve_arm_q("UpperArm.L", ua_l_dir, pole_l_w)
        fa_l_q = (ua_l_dir.rotation_difference(fa_l_dir) @ ua_l_q).normalized()
        hand_l_extra_w = (spine_world_q @ st["hand_l_extra_q"] @ spine_world_q.inverted()).normalized()  # type: ignore[operator]
        hand_l_q = (hand_l_extra_w @ fa_l_q).normalized()
        set_bone_world_q("UpperArm.L", ua_l_q, prev_local, wd)
        set_bone_world_q("Forearm.L", fa_l_q, prev_local, wd)
        set_bone_world_q("Hand.L", hand_l_q, prev_local, wd)

        bpy.context.view_layer.update()

        # Mantener la Kubikiribōchō FIJA sobre la espalda (`BackMount`)
        desired_weapon_delta_w = (spine_world_q @ back_delta_q).normalized()
        desired_weapon_head_w = spine_head_w + (spine_world_q @ (back_weapon_head_rest - spine_head_rest))
        hand_r_pose_m = rig.matrix_world @ pb["Hand.R"].matrix
        weapon_head_no_loc_w = hand_r_pose_m @ weapon_local_offset_in_hand
        offset_w = desired_weapon_head_w - weapon_head_no_loc_w

        pb["Weapon"].location = Vector((0.0, 0.0, 0.0))
        set_bone_world_q("Weapon", desired_weapon_delta_w, prev_local, wd)
        bpy.context.view_layer.update()
        parent_to_weapon_rot = (rig.matrix_world.to_quaternion() @ wd["Hand.R"] @ basis["Weapon"]).normalized()
        pb["Weapon"].location = parent_to_weapon_rot.inverted() @ offset_w

        bpy.context.view_layer.update()

        if foot_objs:
            min_z = compute_foot_min_z(foot_objs)
            shift_z = -min_z
            pb["Root"].location = basis["Root"].inverted() @ (root_loc_w + Vector((0.0, 0.0, shift_z)))
            bpy.context.view_layer.update()

        for b in pb:
            b.keyframe_insert(data_path="rotation_quaternion", frame=frame)
        pb["Root"].keyframe_insert(data_path="location", frame=frame)
        pb["Weapon"].keyframe_insert(data_path="location", frame=frame)

        if frame in (0, 6, 12, 18, 27, 42):
            dg = bpy.context.evaluated_depsgraph_get()
            ev = cleaver.evaluated_get(dg)
            pts = np.array([[*(ev.matrix_world @ v.co)] for v in ev.data.vertices], dtype=np.float64)
            cur_c = Vector(pts.mean(axis=0).tolist())
            exp_c = (rig.matrix_world @ pb["Spine"].head) + (spine_world_q @ (orig_center - spine_head_rest))
            err = (cur_c - exp_c).length
            hr_pos = rig.matrix_world @ pb["Hand.R"].head
            hl_pos = rig.matrix_world @ pb["Hand.L"].head
            print(
                f"F{frame:02d}: RootY={(rig.matrix_world @ pb['Root'].head).y:.2f}, "
                f"RootZ={(rig.matrix_world @ pb['Root'].head).z:.2f}, "
                f"HandR=({hr_pos.x:.2f},{hr_pos.y:.2f},{hr_pos.z:.2f}), "
                f"HandL=({hl_pos.x:.2f},{hl_pos.y:.2f},{hl_pos.z:.2f}), "
                f"BackMountErr={err:.4f}",
                flush=True,
            )

    for mframe, mname in (
        (6, "Seal1"),
        (12, "Seal2"),
        (18, "ChargeBack"),
        (27, "DragonLaunch"),
        (42, "RecoverEnd"),
    ):
        pm = action.pose_markers.new(mname)
        pm.frame = mframe

    for im in bpy.data.images:
        if im.source == "FILE" and not im.packed_file and im.filepath:
            abs_p = Path(bpy.path.abspath(im.filepath))
            if abs_p.is_file():
                try:
                    im.pack()
                except Exception:
                    pass

    sc.frame_set(0)
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT_BLEND))
    print(f"SAVED_BLEND: {OUT_BLEND}", flush=True)

    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    for o in sc.objects:
        if o.type == "MESH":
            o.select_set(True)
    bpy.context.view_layer.objects.active = rig

    bpy.ops.export_scene.fbx(
        filepath=str(OUT_FBX),
        use_selection=True,
        object_types={"ARMATURE", "MESH"},
        bake_anim=True,
        bake_anim_use_all_bones=True,
        bake_anim_use_nla_strips=False,
        bake_anim_use_all_actions=False,
        bake_anim_force_startend_keying=True,
        bake_anim_step=1.0,
        bake_anim_simplify_factor=0.0,
        add_leaf_bones=False,
        axis_forward="Z",
        axis_up="Y",
        apply_scale_options="FBX_SCALE_UNITS",
        path_mode="COPY",
        embed_textures=True,
    )
    print(f"EXPORTED_FBX: {OUT_FBX} ({OUT_FBX.stat().st_size} bytes)", flush=True)

    end_sha = sha256_file(SRC_BLEND)
    if end_sha != src_sha:
        raise RuntimeError(f"ALERTA: SHA256 de {SRC_BLEND} cambió ({src_sha} -> {end_sha})")
    print("SHA256_OK: original intacto.", flush=True)


if __name__ == "__main__":
    main()
