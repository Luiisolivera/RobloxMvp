"""Genera el segundo ataque firma de Zabuza (`Zabuza_SilentKill` / Asesinato Silencioso, 30 FPS).

Reutiliza las utilidades probadas de `tools/generate_zabuza_attack.py` SIN modificar
nunca `art/Bosses/Zabuza/Zabuza.blend` (verifica SHA256 antes y después):
- F0..F15  (0.50 s): Acecho agachado, espada baja pegada al cuerpo, casi inmóvil.
- F15..F18 (0.10 s): Desaparición con impulso corto hacia delante.
- F18..F27 (0.30 s): Reaparición de perfil con la espada ya levantada (ventana de reacción).
- F27..F31 (0.15 s): Corte diagonal rápido del hombro derecho a la cadera izquierda (marker F29).
- F31..F43 (0.40 s): Recuperación lenta y apoyo de la espada sobre el hombro derecho.
"""
from __future__ import annotations

import sys
from pathlib import Path
from typing import Dict, List

import bpy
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

FRAME_START = 0
FRAME_END = 43
ACTION_NAME = "Zabuza_SilentKill"
OUT_BLEND = OUT_DIR / "Zabuza_SilentKill.blend"
OUT_FBX = OUT_DIR / "Animaciones" / "Zabuza_SilentKill.fbx"


def build_silent_kill_pose(frame: int) -> Dict[str, object]:
    """Evalúa la pose exacta de las 5 fases del Asesinato Silencioso."""
    f = float(frame)

    # En F18 la posición Y se reinicia a 0 porque el servidor teletransporta a Zabuza detrás del rival.
    if frame < 18:
        root_y = float(
            eval_curve(
                f,
                [
                    (0, 0.0, "lin"),
                    (15, 0.05, "io3"),
                    (18, -2.25, "in"),  # Impulso corto al desaparecer
                ],
            )
        )
    else:
        root_y = float(
            eval_curve(
                f,
                [
                    (18, 0.0, "lin"),
                    (27, -0.15, "io3"),  # Pausa tensa antes de cortar
                    (31, -0.95, "in3"),  # Embestida del corte diagonal
                    (43, -0.55, "io3"),  # Se endereza y asienta
                ],
            )
        )

    root_x = float(
        eval_curve(
            f,
            [
                (0, 0.0, "lin"),
                (15, -0.15, "io3"),
                (18, 0.0, "lin"),
                (27, -0.25, "io3"),
                (31, 0.25, "out"),
                (43, 0.0, "io3"),
            ],
        )
    )

    root_z_off = float(
        eval_curve(
            f,
            [
                (0, -0.85, "lin"),
                (6, -1.00, "io3"),
                (14, -1.02, "lin"),
                (18, -0.75, "in"),
                (27, -0.35, "io3"),
                (31, -0.75, "in3"),
                (43, 0.0, "io3"),
            ],
        )
    )

    # Rotación de cuerpo (reaparece ligeramente de perfil, abre cadera primero en el corte)
    if frame < 18:
        root_yaw = float(eval_curve(f, [(0, -14.0, "lin"), (15, -18.0, "io3"), (18, -12.0, "in")]))
        spine_yaw = float(eval_curve(f, [(0, -12.0, "lin"), (15, -16.0, "io3"), (18, -14.0, "in")]))
    else:
        root_yaw = float(
            eval_curve(
                f,
                [
                    (18, -24.0, "lin"),   # Perfilado listo para descargar
                    (27, -28.0, "io3"),   # Máxima torsión de pausa
                    (29, 10.0, "in"),     # Cadera dispara el corte
                    (31, 28.0, "out"),
                    (43, -10.0, "io3"),   # Pose heroica final
                ],
            )
        )
        spine_yaw = float(
            eval_curve(
                f,
                [
                    (18, -24.0, "lin"),
                    (27, -30.0, "io3"),
                    (29, 16.0, "in3"),    # Latigazo diagonal de torso
                    (31, 38.0, "out"),
                    (43, -6.0, "io3"),
                ],
            )
        )

    root_pitch = float(
        eval_curve(
            f,
            [
                (0, 10.0, "lin"),
                (14, 12.0, "lin"),
                (18, 16.0, "in"),
                (27, 6.0, "io3"),
                (31, 12.0, "in3"),
                (43, 2.0, "io3"),
            ],
        )
    )
    spine_pitch = float(
        eval_curve(
            f,
            [
                (0, 22.0, "lin"),     # Muy agachado acechando
                (6, 26.0, "io3"),
                (14, 27.0, "lin"),    # Casi inmóvil
                (18, 34.0, "in"),     # Impulso raso al desaparecer
                (27, 4.0, "io3"),     # Erguido con espada en alto
                (31, 22.0, "in3"),    # Descarga diagonal
                (43, -2.0, "io3"),    # Erguido relajado
            ],
        )
    )
    spine_roll = float(
        eval_curve(
            f,
            [
                (0, -4.0, "lin"),
                (15, -5.0, "lin"),
                (18, -8.0, "lin"),
                (27, -10.0, "io3"),
                (31, 10.0, "out"),    # Inclinación natural hombro→cadera
                (43, 2.0, "io3"),
            ],
        )
    )

    # Cabeza fija mirando al enemigo en todo momento
    head_yaw = clamp(-(root_yaw + spine_yaw) * 0.85, -52.0, 52.0)
    head_pitch = float(
        eval_curve(
            f,
            [
                (0, -24.0, "lin"),
                (14, -28.0, "lin"),
                (18, -32.0, "in"),
                (27, -6.0, "io3"),
                (31, -18.0, "in3"),
                (43, 2.0, "io3"),
            ],
        )
    )

    # Piernas R15 anatómicas (Thigh X < 0 adelante, Shin X >= 0 siempre hacia atrás, máx 55°)
    thigh_l_x = float(
        eval_curve(
            f,
            [
                (0, -36.0, "lin"),
                (6, -42.0, "io3"),
                (14, -42.0, "lin"),
                (18, -48.0, "in"),
                (27, -26.0, "io3"),
                (31, -44.0, "in3"),
                (43, -8.0, "io3"),
            ],
        )
    )
    shin_l_x = float(
        eval_curve(
            f,
            [
                (0, 44.0, "lin"),
                (6, 52.0, "io3"),
                (14, 52.0, "lin"),
                (18, 54.0, "in"),
                (27, 32.0, "io3"),
                (31, 52.0, "in3"),
                (43, 10.0, "io3"),
            ],
        )
    )
    thigh_r_x = float(
        eval_curve(
            f,
            [
                (0, 18.0, "lin"),
                (6, 22.0, "io3"),
                (14, 22.0, "lin"),
                (18, 30.0, "in"),
                (27, 16.0, "io3"),
                (31, 24.0, "in3"),
                (43, 6.0, "io3"),
            ],
        )
    )
    shin_r_x = float(
        eval_curve(
            f,
            [
                (0, 30.0, "lin"),
                (6, 36.0, "io3"),
                (14, 36.0, "lin"),
                (18, 28.0, "in"),
                (27, 22.0, "io3"),
                (31, 34.0, "in3"),
                (43, 8.0, "io3"),
            ],
        )
    )
    stride_heel_r = float(eval_curve(f, [(0, 0.0, "lin"), (15, 0.0, "lin"), (18, 14.0, "in"), (22, 0.0, "out"), (43, 0.0, "lin")]))
    foot_l_x = clamp(-(root_pitch + thigh_l_x + shin_l_x), -40.0, 40.0)
    foot_r_x = clamp(-(root_pitch + thigh_r_x + shin_r_x) + stride_heel_r, -40.0, 40.0)

    # Objetivo de la Kubikiribōchō:
    # - En F18 cambia instantáneamente a la pose alta detrás del objetivo (coincide con el teletransporte)
    if frame < 18:
        grip_rel: Vector = eval_curve(
            f,
            [
                (0, Vector((-2.78, -0.70, -0.42)), "lin"),
                (6, Vector((-2.82, -0.58, -0.52)), "io3"),   # Acecho bajo y despejado del costado derecho
                (14, Vector((-2.84, -0.55, -0.55)), "lin"),  # Casi inmóvil
                (18, Vector((-2.90, -0.25, -0.38)), "in"),   # Impulso corto con espada baja
            ],
        )  # type: ignore[assignment]
        weapon_dir_rel: Vector = eval_curve(
            f,
            [
                (0, Vector((-0.52, 0.85, -0.08)), "lin"),
                (6, Vector((-0.48, 0.87, -0.05)), "io3"),    # Hoja atrás-derecha despejada de la cadera
                (14, Vector((-0.48, 0.87, -0.04)), "lin"),
                (18, Vector((-0.56, 0.82, -0.04)), "in"),
            ],
        )  # type: ignore[assignment]
        blade_up_rel: Vector = eval_curve(
            f,
            [
                (0, Vector((-0.72, -0.18, 0.67)), "lin"),
                (18, Vector((-0.76, -0.20, 0.62)), "lin"),
            ],
        )  # type: ignore[assignment]
        two_hand_weight = 0.0
    else:
        grip_rel = eval_curve(
            f,
            [
                (18, Vector((-2.05, -0.95, 2.05)), "lin"),   # Reaparece con espada levantada
                (27, Vector((-2.15, -1.05, 2.20)), "io3"),   # Pausa tensa (0.3 s reacción)
                (29, Vector((-0.35, -2.35, 0.55)), "in3"),   # Medio del corte diagonal
                (31, Vector((1.65, -1.90, -0.45)), "out"),   # Fin del corte en cadera izquierda
                (36, Vector((-0.85, -1.95, 0.55)), "io3"),   # Retrocede levantando
                (43, Vector((-2.45, -1.25, 1.48)), "io3"),   # Descansando al hombro derecho
            ],
        )  # type: ignore[assignment]
        weapon_dir_rel = eval_curve(
            f,
            [
                (18, Vector((-0.56, 0.30, 0.77)), "lin"),    # Hoja alta sobre hombro derecho
                (27, Vector((-0.62, 0.25, 0.74)), "io3"),    # Lista para descargar
                (29, Vector((0.18, -0.96, -0.16)), "in3"),   # Diagonal frontal cortando al objetivo
                (31, Vector((0.82, -0.48, -0.30)), "out"),   # Termina baja hacia la izquierda
                (36, Vector((-0.30, 0.22, 0.92)), "io3"),    # Elevando hacia el hombro
                (43, Vector((-0.26, 0.89, 0.37)), "io3"),    # Apoyada en hombro derecho
            ],
        )  # type: ignore[assignment]
        blade_up_rel = eval_curve(
            f,
            [
                (18, Vector((0.52, -0.62, 0.58)), "lin"),
                (27, Vector((0.56, -0.60, 0.57)), "io3"),
                (29, Vector((0.55, 0.25, 0.79)), "in3"),     # Filo diagonal hacia abajo-izquierda
                (31, Vector((0.45, 0.35, 0.82)), "out"),
                (43, Vector((-0.35, 0.40, 0.84)), "io3"),
            ],
        )  # type: ignore[assignment]
        two_hand_weight = float(
            eval_curve(
                f,
                [
                    (18, 1.0, "lin"),
                    (31, 1.0, "lin"),
                    (36, 0.25, "out"),
                    (43, 0.0, "io3"),
                ],
            )
        )

    mantle_x = float(
        eval_curve(
            f,
            [
                (0, -8.0, "lin"),
                (14, -10.0, "lin"),
                (18, -34.0, "in"),
                (27, -14.0, "io3"),
                (31, 20.0, "in3"),
                (43, -4.0, "io3"),
            ],
        )
    )

    return {
        "root_loc": Vector((root_x, root_y, root_z_off)),
        "root_q": euler_world_q(root_pitch, 0.0, root_yaw),
        "spine_q": euler_world_q(spine_pitch, spine_roll, spine_yaw),
        "head_q": euler_world_q(head_pitch, 0.0, head_yaw),
        "thigh_l_q": euler_world_q(thigh_l_x, 5.0, 8.0),
        "shin_l_q": euler_world_q(shin_l_x, 0.0, 0.0),
        "foot_l_q": euler_world_q(foot_l_x, 0.0, 0.0),
        "thigh_r_q": euler_world_q(thigh_r_x, -5.0, -8.0),
        "shin_r_q": euler_world_q(shin_r_x, 0.0, 0.0),
        "foot_r_q": euler_world_q(foot_r_x, 0.0, 0.0),
        "grip_rel": grip_rel,
        "weapon_dir_rel": weapon_dir_rel.normalized(),
        "blade_up_rel": blade_up_rel.normalized(),
        "two_hand_weight": two_hand_weight,
        "mantle_q": euler_world_q(mantle_x, -spine_yaw * 0.35, 0.0),
        "mane_q": euler_world_q(mantle_x * 0.6, -spine_yaw * 0.25, 0.0),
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
    orient_and_rebind_cleaver(rig)

    bones = rig.data.bones
    pb = rig.pose.bones
    basis = {b.name: b.matrix_local.to_quaternion() for b in bones}
    rest_dirs = {b.name: (b.tail_local - b.head_local).normalized() for b in bones}
    rest_ups = {b.name: b.z_axis.normalized() for b in bones}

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

    relaxed_l_target_rel = Vector((2.65, -0.35, -1.55))

    for frame in range(FRAME_START, FRAME_END + 1):
        sc.frame_set(frame)
        # Reiniciar transporte paralelo al reaparecer (F18) para evitar arrastrar orientación previa
        if frame == 18:
            prev_arm_dir.clear()
            prev_arm_q.clear()

        st = build_silent_kill_pose(frame)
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

        grip_rel: Vector = st["grip_rel"]  # type: ignore[assignment]
        weapon_dir_rel: Vector = st["weapon_dir_rel"]  # type: ignore[assignment]
        blade_up_rel: Vector = st["blade_up_rel"]  # type: ignore[assignment]
        two_hand_w: float = st["two_hand_weight"]  # type: ignore[assignment]

        f_spine = spine_world_q @ Vector((0.0, -1.0, 0.0))
        f_flat = Vector((f_spine.x, f_spine.y, 0.0))
        if f_flat.length > 1e-4:
            f_flat.normalize()
            yaw_q = Vector((0.0, -1.0, 0.0)).rotation_difference(f_flat)
        else:
            yaw_q = Quaternion((0.0, 0.0, 1.0), root_q.to_euler("XYZ").z)

        chest_offset_w = spine_world_q @ Vector((0.0, 0.0, 1.43))
        grip_r_target_w = spine_head_w + chest_offset_w + (spine_world_q @ grip_rel)
        weapon_dir_w = (yaw_q @ weapon_dir_rel).normalized()
        blade_up_w = (yaw_q @ blade_up_rel).normalized()

        # IK brazo derecho (transporte paralelo continuo)
        pole_r_w = spine_world_q @ Vector((-0.85, 0.55, -0.45))
        elbow_r_w, hand_r_w = solve_two_bone_ik_world(shoulder_r_w, grip_r_target_w, len_ua_r, len_fa_r, pole_r_w, min_ratio=0.78)
        ua_r_dir = (elbow_r_w - shoulder_r_w).normalized()
        fa_r_dir = (hand_r_w - elbow_r_w).normalized()
        ua_r_q = solve_arm_q("UpperArm.R", ua_r_dir, pole_r_w)
        fa_r_q = (ua_r_dir.rotation_difference(fa_r_dir) @ ua_r_q).normalized()
        set_bone_world_q("UpperArm.R", ua_r_q, prev_local, wd)
        set_bone_world_q("Forearm.R", fa_r_q, prev_local, wd)
        set_bone_world_q("Hand.R", fa_r_q, prev_local, wd)

        # IK brazo izquierdo
        grip_l_on_hilt_w = hand_r_w - weapon_dir_w * 0.95
        relaxed_l_w = spine_head_w + chest_offset_w + (spine_world_q @ relaxed_l_target_rel)
        grip_l_target_w = relaxed_l_w.lerp(grip_l_on_hilt_w, two_hand_w)
        pole_l_w = spine_world_q @ Vector((0.85, 0.55, -0.45))
        elbow_l_w, hand_l_w = solve_two_bone_ik_world(shoulder_l_w, grip_l_target_w, len_ua_l, len_fa_l, pole_l_w, min_ratio=0.78)
        ua_l_dir = (elbow_l_w - shoulder_l_w).normalized()
        fa_l_dir = (hand_l_w - elbow_l_w).normalized()
        ua_l_q = solve_arm_q("UpperArm.L", ua_l_dir, pole_l_w)
        fa_l_q = (ua_l_dir.rotation_difference(fa_l_dir) @ ua_l_q).normalized()
        set_bone_world_q("UpperArm.L", ua_l_q, prev_local, wd)
        set_bone_world_q("Forearm.L", fa_l_q, prev_local, wd)
        set_bone_world_q("Hand.L", fa_l_q, prev_local, wd)

        weapon_target_q = aim_bone_world_q(
            Vector((0.0, -1.0, 0.0)),
            weapon_dir_w,
            Vector((0.0, 0.0, 1.0)),
            blade_up_w,
        )
        set_bone_world_q("Weapon", weapon_target_q, prev_local, wd)

        bpy.context.view_layer.update()

        if foot_objs:
            min_z = compute_foot_min_z(foot_objs)
            shift_z = -min_z
            pb["Root"].location = basis["Root"].inverted() @ (root_loc_w + Vector((0.0, 0.0, shift_z)))
            bpy.context.view_layer.update()

        for b in pb:
            b.keyframe_insert(data_path="rotation_quaternion", frame=frame)
        pb["Root"].keyframe_insert(data_path="location", frame=frame)

        if frame in (0, 8, 16, 18, 22, 29, 32, 42):
            cleaver_obj = bpy.data.objects["Cleaver"]
            dg = bpy.context.evaluated_depsgraph_get()
            ev = cleaver_obj.evaluated_get(dg)
            zs = [(ev.matrix_world @ v.co).z for v in ev.data.vertices]
            print(
                f"F{frame:02d}: RootY={(rig.matrix_world @ pb['Root'].head).y:.2f}, "
                f"RootZ={(rig.matrix_world @ pb['Root'].head).z:.2f}, "
                f"HandGap={(hand_r_w - hand_l_w).length:.2f}, "
                f"CleaverZ=[{min(zs):.2f}, {max(zs):.2f}]",
                flush=True,
            )

    for mframe, mname in (
        (6, "StalkHold"),
        (15, "VanishStart"),
        (18, "ReappearReady"),
        (29, "HitSilentSlash"),
        (43, "RecoverShoulder"),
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
