"""Genera el tercer ataque firma de Zabuza (`Zabuza_WaterPrison` / Prisión de Agua, 30 FPS).

Mantiene la Kubikiribōchō (`Cleaver`) exactamente acoplada en la espalda sobre `BackMount`
durante todo el clip mientras Zabuza extiende el brazo derecho para atrapar al rival:
- F0..F9   (0.30 s): Aproximación con paso rápido hacia delante y espada en la espalda.
- F9..F15  (0.20 s): Agarre extendiendo el brazo derecho recto al frente (marker `GrabCheck` F15).
- F15..F26 (Hold dinámico en runtime 2.4 s): Prisión inmóvil con la mano dentro de la esfera.
- F26..F35 (0.30 s): Liberación retirando el brazo y volviendo a postura erguida.
"""
from __future__ import annotations

import sys
from pathlib import Path
from typing import Dict

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

TOOLS_DIR = Path(__file__).resolve().parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

from generate_zabuza_attack import (  # noqa: E402
    FPS,
    OUT_DIR,
    SRC_BLEND,
    WEAPON_HEAD,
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
FRAME_END = 35
ACTION_NAME = "Zabuza_WaterPrison"
OUT_BLEND = OUT_DIR / "Zabuza_WaterPrison.blend"
OUT_FBX = OUT_DIR / "Animaciones" / "Zabuza_WaterPrison.fbx"


def compute_exact_back_transform(
    orig_verts: np.ndarray,
    rebound_verts: np.ndarray,
) -> tuple[Quaternion, Vector]:
    """Recupera la rotación exacta y la posición del origen del hueso `Weapon` para devolver `Cleaver` a la espalda."""
    c_orig = orig_verts.mean(axis=0)
    c_reb = rebound_verts.mean(axis=0)
    p = orig_verts - c_orig
    q = rebound_verts - c_reb
    h = q.T @ p
    u, _, vt = np.linalg.svd(h)
    r_mat = vt.T @ u.T
    if np.linalg.det(r_mat) < 0:
        vt[-1, :] *= -1
        r_mat = vt.T @ u.T
    rot_q = Matrix(r_mat.tolist()).to_quaternion().normalized()
    w_head = np.array([WEAPON_HEAD.x, WEAPON_HEAD.y, WEAPON_HEAD.z], dtype=np.float64)
    back_head = c_orig + r_mat @ (w_head - c_reb)
    return rot_q, Vector(back_head.tolist())


def build_water_prison_pose(frame: int) -> Dict[str, object]:
    """Evalúa la pose exacta de las 4 fases de Prisión de Agua."""
    f = float(frame)

    root_y = float(
        eval_curve(
            f,
            [
                (0, 0.0, "lin"),
                (9, -2.20, "out3"),    # Paso rápido de aproximación
                (15, -2.65, "out"),    # Llega al alcance del agarre
                (26, -2.65, "lin"),    # Inmóvil sosteniendo la esfera
                (35, -2.35, "io3"),    # Leve repliegue al liberar
            ],
        )
    )
    root_z_off = float(
        eval_curve(
            f,
            [
                (0, -0.15, "lin"),
                (9, -0.55, "io3"),
                (15, -0.45, "out"),
                (20, -0.48, "io3"),    # Micro-respiración en prisión
                (24, -0.44, "io3"),
                (26, -0.45, "lin"),
                (35, 0.0, "io3"),
            ],
        )
    )

    root_yaw = float(
        eval_curve(
            f,
            [
                (0, -6.0, "lin"),
                (9, 4.0, "io3"),
                (15, 10.0, "out"),     # Abre cadera para proyectar brazo derecho
                (26, 10.0, "lin"),
                (35, -4.0, "io3"),
            ],
        )
    )
    spine_yaw = float(
        eval_curve(
            f,
            [
                (0, -4.0, "lin"),
                (9, 8.0, "io3"),
                (15, 16.0, "out"),     # Hombro derecho adelantado hacia la esfera
                (20, 15.0, "io3"),
                (24, 16.5, "io3"),
                (26, 16.0, "lin"),
                (35, -2.0, "io3"),
            ],
        )
    )
    root_pitch = float(
        eval_curve(
            f,
            [
                (0, 4.0, "lin"),
                (9, 10.0, "io3"),
                (15, 8.0, "out"),
                (26, 8.0, "lin"),
                (35, 2.0, "io3"),
            ],
        )
    )
    spine_pitch = float(
        eval_curve(
            f,
            [
                (0, 6.0, "lin"),
                (9, 16.0, "io3"),
                (15, 12.0, "out"),
                (20, 13.5, "io3"),
                (24, 11.5, "io3"),
                (26, 12.0, "lin"),
                (35, 0.0, "io3"),
            ],
        )
    )
    head_yaw = clamp(-(root_yaw + spine_yaw) * 0.9, -35.0, 35.0)
    head_pitch = clamp(-(root_pitch + spine_pitch) * 0.75, -28.0, 10.0)

    # Piernas R15 naturales (Thigh X < 0 adelante, Shin X >= 0 siempre hacia atrás, máx 50°)
    thigh_l_x = float(
        eval_curve(
            f,
            [
                (0, -10.0, "lin"),
                (9, -34.0, "io3"),
                (15, -30.0, "out"),
                (26, -30.0, "lin"),
                (35, -8.0, "io3"),
            ],
        )
    )
    shin_l_x = float(
        eval_curve(
            f,
            [
                (0, 12.0, "lin"),
                (9, 44.0, "io3"),
                (15, 38.0, "out"),
                (26, 38.0, "lin"),
                (35, 10.0, "io3"),
            ],
        )
    )
    thigh_r_x = float(
        eval_curve(
            f,
            [
                (0, 8.0, "lin"),
                (9, 20.0, "io3"),
                (15, 18.0, "out"),
                (26, 18.0, "lin"),
                (35, 6.0, "io3"),
            ],
        )
    )
    shin_r_x = float(
        eval_curve(
            f,
            [
                (0, 10.0, "lin"),
                (9, 28.0, "io3"),
                (15, 24.0, "out"),
                (26, 24.0, "lin"),
                (35, 8.0, "io3"),
            ],
        )
    )
    foot_l_x = clamp(-(root_pitch + thigh_l_x + shin_l_x), -38.0, 38.0)
    foot_r_x = clamp(-(root_pitch + thigh_r_x + shin_r_x), -38.0, 38.0)

    # Brazo derecho extendido recto al frente a la altura del hombro (relativo al pecho en Spine)
    hand_r_rel: Vector = eval_curve(
        f,
        [
            (0, Vector((-2.35, -0.85, -1.10)), "lin"),
            (9, Vector((-2.25, -1.45, -0.10)), "io3"),   # Se prepara adelantando mano
            (15, Vector((-1.95, -2.75, 0.88)), "out3"),  # Brazo recto horizontal hacia el rival
            (20, Vector((-1.95, -2.72, 0.92)), "io3"),   # Leve tensión sosteniendo esfera
            (24, Vector((-1.95, -2.78, 0.84)), "io3"),
            (26, Vector((-1.95, -2.75, 0.88)), "lin"),
            (35, Vector((-2.35, -0.55, -1.35)), "io3"),  # Retira el brazo relajado
        ],
    )  # type: ignore[assignment]

    # Brazo izquierdo en guardia shinobi estable
    hand_l_rel: Vector = eval_curve(
        f,
        [
            (0, Vector((2.45, -0.45, -1.35)), "lin"),
            (9, Vector((2.60, 0.25, -0.95)), "io3"),
            (15, Vector((2.50, 0.15, -0.75)), "out"),
            (26, Vector((2.50, 0.15, -0.75)), "lin"),
            (35, Vector((2.55, -0.35, -1.45)), "io3"),
        ],
    )  # type: ignore[assignment]

    mantle_x = float(
        eval_curve(
            f,
            [
                (0, 0.0, "lin"),
                (9, -20.0, "io3"),
                (15, -8.0, "out"),
                (26, -8.0, "lin"),
                (35, -2.0, "io3"),
            ],
        )
    )

    return {
        "root_loc": Vector((0.0, root_y, root_z_off)),
        "root_q": euler_world_q(root_pitch, 0.0, root_yaw),
        "spine_q": euler_world_q(spine_pitch, 0.0, spine_yaw),
        "head_q": euler_world_q(head_pitch, 0.0, head_yaw),
        "thigh_l_q": euler_world_q(thigh_l_x, 5.0, 8.0),
        "shin_l_q": euler_world_q(shin_l_x, 0.0, 0.0),
        "foot_l_q": euler_world_q(foot_l_x, 0.0, 0.0),
        "thigh_r_q": euler_world_q(thigh_r_x, -5.0, -8.0),
        "shin_r_q": euler_world_q(shin_r_x, 0.0, 0.0),
        "foot_r_q": euler_world_q(foot_r_x, 0.0, 0.0),
        "hand_r_rel": hand_r_rel,
        "hand_l_rel": hand_l_rel,
        "mantle_q": euler_world_q(mantle_x, -spine_yaw * 0.25, 0.0),
        "mane_q": euler_world_q(mantle_x * 0.5, -spine_yaw * 0.2, 0.0),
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

    # Capturar la posición EXACTA de Cleaver en la espalda ANTES de moverla a la mano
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
        st = build_water_prison_pose(frame)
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

        # Brazo derecho extendido recto al frente (min_ratio = 0.80 para mantener bloque sólido)
        pole_r_w = spine_world_q @ Vector((-0.85, 0.35, -0.50))
        elbow_r_w, hand_r_w = solve_two_bone_ik_world(shoulder_r_w, hand_r_target_w, len_ua_r, len_fa_r, pole_r_w, min_ratio=0.80)
        ua_r_dir = (elbow_r_w - shoulder_r_w).normalized()
        fa_r_dir = (hand_r_w - elbow_r_w).normalized()
        ua_r_q = solve_arm_q("UpperArm.R", ua_r_dir, pole_r_w)
        fa_r_q = (ua_r_dir.rotation_difference(fa_r_dir) @ ua_r_q).normalized()
        set_bone_world_q("UpperArm.R", ua_r_q, prev_local, wd)
        set_bone_world_q("Forearm.R", fa_r_q, prev_local, wd)
        set_bone_world_q("Hand.R", fa_r_q, prev_local, wd)

        # Brazo izquierdo en guardia shinobi
        pole_l_w = spine_world_q @ Vector((0.85, 0.45, -0.45))
        elbow_l_w, hand_l_w = solve_two_bone_ik_world(shoulder_l_w, hand_l_target_w, len_ua_l, len_fa_l, pole_l_w, min_ratio=0.78)
        ua_l_dir = (elbow_l_w - shoulder_l_w).normalized()
        fa_l_dir = (hand_l_w - elbow_l_w).normalized()
        ua_l_q = solve_arm_q("UpperArm.L", ua_l_dir, pole_l_w)
        fa_l_q = (ua_l_dir.rotation_difference(fa_l_dir) @ ua_l_q).normalized()
        set_bone_world_q("UpperArm.L", ua_l_q, prev_local, wd)
        set_bone_world_q("Forearm.L", fa_l_q, prev_local, wd)
        set_bone_world_q("Hand.L", fa_l_q, prev_local, wd)

        bpy.context.view_layer.update()

        # Mantener la Kubikiribōchō FIJA sobre la espalda (`BackMount`) calculando su transformación relativa a Hand.R
        desired_weapon_delta_w = (spine_world_q @ back_delta_q).normalized()
        desired_weapon_head_w = spine_head_w + (spine_world_q @ (back_weapon_head_rest - spine_head_rest))
        hand_r_pose_m = rig.matrix_world @ pb["Hand.R"].matrix
        weapon_head_no_loc_w = hand_r_pose_m @ weapon_local_offset_in_hand
        offset_w = desired_weapon_head_w - weapon_head_no_loc_w

        # En espacio local de PoseBone `Weapon`: location está en la base de reposo del padre (`Hand.R`) transformada por la rotación actual de `Hand.R` y el offset de `Weapon`
        pb["Weapon"].location = Vector((0.0, 0.0, 0.0))
        set_bone_world_q("Weapon", desired_weapon_delta_w, prev_local, wd)
        bpy.context.view_layer.update()
        # Resolver traslación exacta usando el inverso de la orientación mundo del hueso `Weapon` sin traslación
        weapon_no_loc_m = rig.matrix_world @ pb["Weapon"].matrix
        # `pose_bone.location` actúa en el espacio local de reposo de `Weapon` (después de parent, antes de `rotation_quaternion`? En Blender `M_local = T_rest @ T(loc) @ R(rot)`).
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

        if frame in (0, 9, 15, 22, 34):
            dg = bpy.context.evaluated_depsgraph_get()
            ev = cleaver.evaluated_get(dg)
            pts = np.array([[*(ev.matrix_world @ v.co)] for v in ev.data.vertices], dtype=np.float64)
            cur_c = Vector(pts.mean(axis=0).tolist())
            exp_c = (rig.matrix_world @ pb["Spine"].head) + (spine_world_q @ (orig_center - spine_head_rest))
            err = (cur_c - exp_c).length
            print(
                f"F{frame:02d}: RootY={(rig.matrix_world @ pb['Root'].head).y:.2f}, "
                f"RootZ={(rig.matrix_world @ pb['Root'].head).z:.2f}, "
                f"HandR_Y={(rig.matrix_world @ pb['Hand.R'].head).y:.2f}, "
                f"BackMountErr={err:.4f}",
                flush=True,
            )

    for mframe, mname in ((15, "GrabCheck"), (20, "PrisonHold"), (26, "ReleaseStart")):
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
