"""Genera el ataque firma de 5 fases de Zabuza (`Zabuza_HeavySpinSlash`, 30 FPS).

Crea una copia de trabajo SIN modificar nunca `art/Bosses/Zabuza/Zabuza.blend`
(verifica SHA256 antes y después), mueve la malla `Cleaver` (Kubikiribōchō) a un
nuevo hueso `Weapon` hijo de `Hand.R`, anima los frames 0..51 (1.7 s) usando IK
analítica de 2 huesos para el agarre a dos manos y exporta `.blend` + `.fbx`
compatibles con Cascadeur 2026.3.2 y Roblox Studio.
"""
from __future__ import annotations

import hashlib
import math
from math import cos, pi, radians as rad, sin
from pathlib import Path
from typing import Dict, List, Tuple

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

ROOT = Path(__file__).resolve().parents[1]
SRC_BLEND = ROOT / "art" / "Bosses" / "Zabuza" / "Zabuza.blend"
OUT_DIR = ROOT / "art" / "Bosses" / "Zabuza" / "Motion"
OUT_BLEND = OUT_DIR / "Zabuza_HeavySpinSlash.blend"
OUT_FBX = OUT_DIR / "Animaciones" / "Zabuza_HeavySpinSlash.fbx"

FPS = 30
FRAME_START = 0
FRAME_END = 51
ACTION_NAME = "Zabuza_HeavySpinSlash"

# Posición neutra del hueso Weapon relativa al espacio mundo en pose de descanso
WEAPON_HEAD = Vector((-4.84, 0.0, 6.33))
WEAPON_TAIL = Vector((-4.84, -3.5, 6.33))
HILT_BACK_OFFSET = 1.65  # Distancia desde el pomo hasta la mano derecha (agarre principal)


def sha256_file(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def clamp(v: float, lo: float = 0.0, hi: float = 1.0) -> float:
    return lo if v < lo else (hi if v > hi else v)


def smoothstep(t: float) -> float:
    t = clamp(t, 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def ease_in_quad(t: float) -> float:
    t = clamp(t, 0.0, 1.0)
    return t * t


def ease_out_quad(t: float) -> float:
    t = clamp(t, 0.0, 1.0)
    return 1.0 - (1.0 - t) * (1.0 - t)


def ease_out_cubic(t: float) -> float:
    t = clamp(t, 0.0, 1.0)
    u = 1.0 - t
    return 1.0 - u * u * u


def ease_in_cubic(t: float) -> float:
    t = clamp(t, 0.0, 1.0)
    return t * t * t


def ease_in_out_cubic(t: float) -> float:
    t = clamp(t, 0.0, 1.0)
    if t < 0.5:
        return 4.0 * t * t * t
    return 1.0 - ((-2.0 * t + 2.0) ** 3) / 2.0


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def lerp_vec(a: Vector, b: Vector, t: float) -> Vector:
    return a.lerp(b, t)


def lerp_tuple3(a: Tuple[float, float, float], b: Tuple[float, float, float], t: float) -> Tuple[float, float, float]:
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


def eval_curve(frame: float, keys: List[Tuple[float, object, str]]) -> object:
    """Evalúa una curva por tramos (frame, valor, easing_del_tramo)."""
    if frame <= keys[0][0]:
        return keys[0][1]
    for i in range(len(keys) - 1):
        f0, v0, _ = keys[i]
        f1, v1, ease_name = keys[i + 1]
        if frame <= f1:
            u = (frame - f0) / max(1e-6, f1 - f0)
            if ease_name == "in":
                w = ease_in_quad(u)
            elif ease_name == "out":
                w = ease_out_quad(u)
            elif ease_name == "in3":
                w = ease_in_cubic(u)
            elif ease_name == "out3":
                w = ease_out_cubic(u)
            elif ease_name == "io3":
                w = ease_in_out_cubic(u)
            elif ease_name == "lin":
                w = clamp(u)
            else:
                w = smoothstep(u)
            if isinstance(v0, (int, float)):
                return lerp(float(v0), float(v1), w)
            if isinstance(v0, Vector):
                return lerp_vec(v0, v1, w)
            if isinstance(v0, Quaternion):
                return v0.slerp(v1, w)
            if isinstance(v0, tuple):
                return lerp_tuple3(v0, v1, w)
    return keys[-1][1]


def euler_world_q(rx_deg: float, ry_deg: float, rz_deg: float) -> Quaternion:
    """Construye un cuaternión de rotación en convenciones de Zabuza (XYZ)."""
    qx = Quaternion((1.0, 0.0, 0.0), rad(rx_deg))
    qy = Quaternion((0.0, 1.0, 0.0), rad(ry_deg))
    qz = Quaternion((0.0, 0.0, 1.0), rad(rz_deg))
    return qz @ qy @ qx


def make_basis_q(forward: Vector, up_hint: Vector) -> Quaternion:
    """Matriz de orientación con eje local -Y hacia `forward` y eje +Z hacia `up_hint`."""
    f = forward.normalized()
    # local Y+ = -forward (convención Blender del rig: frente hacia -Y)
    y_axis = -f
    u = up_hint - y_axis * up_hint.dot(y_axis)
    if u.length < 1e-4:
        fallback = Vector((1.0, 0.0, 0.0)) if abs(y_axis.x) < 0.8 else Vector((0.0, 0.0, 1.0))
        u = fallback - y_axis * fallback.dot(y_axis)
    z_axis = u.normalized()
    x_axis = y_axis.cross(z_axis).normalized()
    z_axis = x_axis.cross(y_axis).normalized()
    rot_m = Matrix((x_axis, y_axis, z_axis)).transposed()
    return rot_m.to_quaternion().normalized()


def orient_and_rebind_cleaver(rig: bpy.types.Object) -> float:
    """Re-orienta `Cleaver` en la mano derecha y lo vincula al nuevo hueso `Weapon`."""
    cleaver = bpy.data.objects["Cleaver"]
    mw = cleaver.matrix_world.copy()
    verts_w = [mw @ v.co for v in cleaver.data.vertices]
    pts = np.array([[v.x, v.y, v.z] for v in verts_w], dtype=np.float64)

    # Identificar empuñadura (arriba en Z) y punta de la hoja (abajo en Z)
    z_max = float(pts[:, 2].max())
    z_min = float(pts[:, 2].min())
    top_pts = pts[pts[:, 2] > z_max - 1.8]
    bot_pts = pts[pts[:, 2] < z_min + 2.2]
    top_c = Vector(top_pts.mean(axis=0))
    bot_c = Vector(bot_pts.mean(axis=0))

    # Eje principal: desde empuñadura hacia punta de la hoja
    axis_raw = (bot_c - top_c).normalized()

    # Estimar el vector del plano (espesor mínimo) mediante PCA sobre los vértices centrados
    centered = pts - pts.mean(axis=0)
    cov = np.cov(centered.T)
    eigvals, eigvecs = np.linalg.eigh(cov)
    normal_raw = Vector(eigvecs[:, 0]).normalized()  # menor varianza = normal a la cara plana
    # Asegurar ortogonalidad respecto al eje de la hoja
    normal_raw = (normal_raw - axis_raw * normal_raw.dot(axis_raw)).normalized()
    width_raw = axis_raw.cross(normal_raw).normalized()

    # Determinar de qué lado está el filo (la mitad de la hoja con el agujero/corte suele ser más ancha)
    proj_axis = (pts - np.array([top_c.x, top_c.y, top_c.z])) @ np.array([axis_raw.x, axis_raw.y, axis_raw.z])
    proj_width = (pts - np.array([top_c.x, top_c.y, top_c.z])) @ np.array([width_raw.x, width_raw.y, width_raw.z])
    blade_mask = proj_axis > 3.5
    if blade_mask.any():
        # Mantener coherencia para que el lado con mayor extensión apunte hacia -Z (filo abajo)
        w_min = float(proj_width[blade_mask].min())
        w_max = float(proj_width[blade_mask].max())
        if abs(w_min) > abs(w_max):
            width_raw = -width_raw
            normal_raw = -normal_raw

    # Punto del pomo (extremo inicial a lo largo de axis_raw) y longitud total
    pomo_proj = float(proj_axis.min())
    tip_proj = float(proj_axis.max())
    total_len = tip_proj - pomo_proj
    pomo_pt = top_c + axis_raw * pomo_proj
    grip_pt = pomo_pt + axis_raw * HILT_BACK_OFFSET
    blade_len = tip_proj - (pomo_proj + HILT_BACK_OFFSET)

    # Base destino en pose neutra:
    # - normal de la hoja -> +X (caras planas en YZ)
    # - dirección hacia la punta -> -Y (adelante)
    # - filo (width) -> -Z (abajo)
    # Verificar orientación derecha (det = +1)
    dst_x = Vector((1.0, 0.0, 0.0))
    dst_y = Vector((0.0, -1.0, 0.0))
    dst_z = Vector((0.0, 0.0, -1.0))
    src_m = Matrix((normal_raw, axis_raw, width_raw)).transposed()
    dst_m = Matrix((dst_x, dst_y, dst_z)).transposed()
    if src_m.determinant() < 0:
        normal_raw = -normal_raw
        src_m = Matrix((normal_raw, axis_raw, width_raw)).transposed()
    rot = dst_m @ src_m.inverted()

    # Aplicar transformación en los vértices locales de Cleaver para alinearla con WEAPON_HEAD
    mw_inv = mw.inverted()
    for v in cleaver.data.vertices:
        p_w = mw @ v.co
        new_w = WEAPON_HEAD + (rot @ (p_w - grip_pt))
        v.co = mw_inv @ new_w
    cleaver.data.update()

    # Crear hueso `Weapon` hijo de `Hand.R` en Edit Mode
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    eb = rig.data.edit_bones
    if "Weapon" in eb:
        eb.remove(eb["Weapon"])
    wb = eb.new("Weapon")
    wb.head = WEAPON_HEAD
    wb.tail = WEAPON_TAIL
    wb.parent = eb["Hand.R"]
    wb.use_connect = False
    wb.align_roll(Vector((0.0, 0.0, 1.0)))
    bpy.ops.object.mode_set(mode="OBJECT")

    # Re-asignar todos los vértices de `Cleaver` exclusivamente al grupo `Weapon`
    cleaver.vertex_groups.clear()
    vg = cleaver.vertex_groups.new(name="Weapon")
    vg.add(list(range(len(cleaver.data.vertices))), 1.0, "REPLACE")

    print(
        f"CLEAVER_REBOUND: total_len={total_len:.3f}, blade_len={blade_len:.3f}, "
        f"grip_from_pomo={HILT_BACK_OFFSET:.2f}, verts={len(cleaver.data.vertices)}",
        flush=True,
    )
    return blade_len


def solve_two_bone_ik_world(
    shoulder: Vector,
    target: Vector,
    len1: float,
    len2: float,
    pole_dir: Vector,
    min_ratio: float = 0.78,
) -> Tuple[Vector, Vector]:
    """Calcula posiciones mundo (elbow, hand) con flexión limitada para evitar pellizcos en rigs blocky."""
    to_t = target - shoulder
    dist = to_t.length
    max_d = (len1 + len2) * 0.992
    min_d = max(abs(len1 - len2) + 0.05, (len1 + len2) * min_ratio)
    if dist < 1e-5:
        dir_t = Vector((0.0, -1.0, 0.0))
        d = min_d
    else:
        dir_t = to_t / dist
        d = clamp(dist, min_d, max_d)
    eff_target = shoulder + dir_t * d

    # Ley de cosenos
    cos_a = clamp((len1 * len1 + d * d - len2 * len2) / (2.0 * len1 * d), -1.0, 1.0)
    angle = math.acos(cos_a)

    bend = pole_dir - dir_t * pole_dir.dot(dir_t)
    if bend.length < 1e-4:
        fallback = Vector((0.0, 1.0, -0.5)).normalized()
        bend = fallback - dir_t * fallback.dot(dir_t)
    bend.normalize()

    elbow = shoulder + dir_t * (len1 * cos(angle)) + bend * (len1 * sin(angle))
    return elbow, eff_target


def aim_bone_world_q(rest_dir: Vector, target_dir: Vector, rest_up: Vector, up_hint: Vector) -> Quaternion:
    """Devuelve el cuaternión delta en espacio mundo que lleva (rest_dir, rest_up) a (target_dir, up_hint)."""
    rd = rest_dir.normalized()
    td = target_dir.normalized()
    q_dir = rd.rotation_difference(td)

    # Ajustar twist alrededor de td para que rest_up se alinee hacia up_hint
    cur_up = (q_dir @ rest_up).normalized()
    uh = up_hint - td * up_hint.dot(td)
    cu = cur_up - td * cur_up.dot(td)
    if uh.length > 1e-3 and cu.length > 1e-3:
        uh.normalize()
        cu.normalize()
        ang = math.atan2(td.dot(cu.cross(uh)), clamp(cu.dot(uh), -1.0, 1.0))
        q_twist = Quaternion(td, ang)
        return (q_twist @ q_dir).normalized()
    return q_dir.normalized()


def compute_foot_min_z(foot_objs: List[bpy.types.Object]) -> float:
    dg = bpy.context.evaluated_depsgraph_get()
    min_z = 1e9
    for obj in foot_objs:
        ev = obj.evaluated_get(dg)
        mw = ev.matrix_world
        for v in ev.data.vertices:
            z = (mw @ v.co).z
            if z < min_z:
                min_z = z
    return min_z


def build_attack_pose(frame: int, blade_len: float) -> Dict[str, object]:
    """Define la coreografía exacta de las 5 fases en coordenadas relativas al cuerpo."""
    f = float(frame)

    # Desplazamiento horizontal del cuerpo (zancada real hacia -Y durante el impulso)
    root_y = float(
        eval_curve(
            f,
            [
                (0, 0.0, "lin"),
                (12, 0.25, "io3"),    # Ligero repliegue al cargar
                (18, -3.4, "in"),     # Zancada explosiva hacia el enemigo
                (24, -4.4, "out"),    # Inercia del barrido horizontal
                (31, -5.0, "io3"),    # Cierre del giro 360° en avance
                (36, -5.5, "in"),     # Impacto vertical adelante
                (41, -5.5, "lin"),    # Hold clavado en suelo
                (51, -5.2, "io3"),    # Asentamiento erguido al hombro
            ],
        )
    )
    root_x = float(
        eval_curve(
            f,
            [
                (0, 0.0, "lin"),
                (12, -0.35, "io3"),
                (18, -0.1, "io3"),
                (24, 0.25, "out"),
                (31, 0.1, "io3"),
                (36, 0.0, "in"),
                (51, 0.0, "io3"),
            ],
        )
    )
    # Altura de Root (offset sobre la pose base; luego se ajusta contacto Z=0)
    root_z_off = float(
        eval_curve(
            f,
            [
                (0, -0.25, "lin"),
                (12, -1.05, "io3"),   # Preparación agachada
                (18, -0.85, "io3"),   # Zancada baja
                (24, -0.65, "out"),   # Giro horizontal
                (28, 0.72, "out3"),   # Salto raso en el giro 360°
                (31, 0.35, "io3"),    # Ápice del corte vertical
                (36, -1.15, "in3"),   # Absorción pesada del impacto
                (41, -1.10, "lin"),   # Hold clavado
                (51, 0.0, "io3"),     # Erguido con espada al hombro
            ],
        )
    )

    # Rotación de cadera (Root Z acumulado: giro continuo +360° desde barrido F24->F31!)
    root_yaw = float(
        eval_curve(
            f,
            [
                (0, -8.0, "lin"),
                (12, -46.0, "io3"),   # Carga hacia la derecha
                (18, -32.0, "in"),    # Zancada con cadera aún cargada
                (20, 12.0, "in"),     # CADERA dispara primero
                (22, 42.0, "out"),
                (24, 62.0, "out"),    # Fin tajo horizontal
                (31, 412.0, "io3"),   # GIRO COMPLETO 360° (+350° sobre F24 -> 360° desde F20+)
                (36, 360.0, "in"),    # Alineado limpio frente al objetivo (-Y)
                (41, 360.0, "lin"),
                (51, 348.0, "io3"),   # Pose heroica ligeramente perfilada
            ],
        )
    )
    root_pitch = float(
        eval_curve(
            f,
            [
                (0, 4.0, "lin"),
                (12, 10.0, "io3"),
                (18, 12.0, "in"),
                (24, 8.0, "out"),
                (28, 6.0, "io3"),
                (31, -4.0, "out"),    # Se arquea ligeramente atrás antes del vertical
                (36, 14.0, "in3"),    # Base de cadera atlética al clavar
                (41, 12.0, "lin"),
                (51, 2.0, "io3"),
            ],
        )
    )
    root_roll = float(
        eval_curve(
            f,
            [
                (0, 0.0, "lin"),
                (12, -6.0, "io3"),
                (18, -4.0, "io3"),
                (24, 8.0, "out"),
                (28, 12.0, "io3"),
                (31, 0.0, "io3"),
                (36, 0.0, "in"),
                (51, -2.0, "io3"),
            ],
        )
    )

    # Torso (Spine) — retraso de cadena cinética: sigue a la cadera en F20->F22
    spine_yaw = float(
        eval_curve(
            f,
            [
                (0, -4.0, "lin"),
                (12, -30.0, "io3"),   # Torsión fuerte de preparación
                (18, -28.0, "lin"),   # Mantiene torsión en impulso
                (20, -18.0, "in"),    # Aún detrás de la cadera
                (22, 26.0, "in"),     # TORSO alcanza y sobrepasa
                (24, 42.0, "out"),
                (31, 10.0, "io3"),    # Se prepara derecho arriba para el vertical
                (36, 0.0, "in"),
                (41, 0.0, "lin"),
                (51, -6.0, "io3"),
            ],
        )
    )
    spine_pitch = float(
        eval_curve(
            f,
            [
                (0, 8.0, "lin"),
                (12, 20.0, "io3"),
                (18, 26.0, "in"),
                (24, 16.0, "out"),
                (31, -12.0, "out"),   # Apertura de pecho arriba
                (36, 30.0, "in3"),    # Cierra fuerte hacia adelante al clavar
                (41, 27.0, "lin"),
                (51, -2.0, "io3"),
            ],
        )
    )
    spine_roll = float(
        eval_curve(
            f,
            [
                (0, 0.0, "lin"),
                (12, -5.0, "io3"),
                (18, -4.0, "io3"),
                (24, 6.0, "out"),
                (31, -4.0, "io3"),
                (36, 0.0, "in"),
                (51, 3.0, "io3"),
            ],
        )
    )

    # Cabeza mantiene la mirada fija al frente salvo durante la parte rápida del giro
    head_yaw = float(
        eval_curve(
            f,
            [
                (0, 10.0, "lin"),
                (12, 58.0, "io3"),    # Compensa cadera+torso para mirar al enemigo
                (18, 46.0, "io3"),
                (24, -45.0, "out"),   # Sigue el objetivo al terminar el horizontal
                (31, -25.0, "io3"),
                (36, 0.0, "in"),
                (51, 14.0, "io3"),
            ],
        )
    )
    head_pitch = float(
        eval_curve(
            f,
            [
                (0, -10.0, "lin"),
                (12, -24.0, "io3"),
                (18, -32.0, "in"),
                (24, -18.0, "out"),
                (31, 6.0, "io3"),
                (36, -18.0, "in"),
                (51, 2.0, "io3"),
            ],
        )
    )

    # Piernas R15 suaves y anatómicas (-Y frente, -Z abajo):
    # - Thigh X negativo = muslo hacia ADELANTE (-Y); positivo = hacia ATRÁS (+Y).
    # - Shin X (rodilla) SIEMPRE >= 0 y acotado (<=58°) para doblar limpio sin pellizco blocky.
    thigh_l_x = float(
        eval_curve(
            f,
            [
                (0, -12.0, "lin"),
                (12, -40.0, "io3"),   # Agachado adelantado
                (18, -46.0, "in"),    # Zancada atlética
                (24, -32.0, "out"),   # Transferencia de peso en tajo
                (28, -28.0, "io3"),   # Giro en el aire
                (31, -22.0, "io3"),
                (36, -46.0, "in3"),   # Aterrizaje firme y natural
                (41, -44.0, "lin"),
                (51, -8.0, "io3"),    # Erguido
            ],
        )
    )
    shin_l_x = float(
        eval_curve(
            f,
            [
                (0, 14.0, "lin"),
                (12, 50.0, "io3"),
                (18, 52.0, "in"),
                (24, 38.0, "out"),
                (28, 46.0, "io3"),
                (31, 30.0, "io3"),
                (36, 58.0, "in3"),
                (41, 54.0, "lin"),
                (51, 10.0, "io3"),
            ],
        )
    )
    thigh_r_x = float(
        eval_curve(
            f,
            [
                (0, 8.0, "lin"),
                (12, 20.0, "io3"),    # Apoyo trasero firme
                (18, 28.0, "in"),     # Empuje hacia adelante
                (24, 16.0, "out"),
                (28, 8.0, "io3"),
                (31, 16.0, "io3"),
                (36, 26.0, "in3"),    # Base ancha en el impacto
                (41, 24.0, "lin"),
                (51, 6.0, "io3"),
            ],
        )
    )
    shin_r_x = float(
        eval_curve(
            f,
            [
                (0, 12.0, "lin"),
                (12, 28.0, "io3"),
                (18, 24.0, "in"),
                (24, 22.0, "out"),
                (28, 38.0, "io3"),
                (31, 24.0, "io3"),
                (36, 36.0, "in3"),
                (41, 34.0, "lin"),
                (51, 8.0, "io3"),
            ],
        )
    )

    # Compensación de tobillos para sandalias planas en suelo + ligero empuje de punta
    # en la zancada (talón trasero) y en el salto del giro 360°.
    air_toe = float(
        eval_curve(
            f,
            [
                (0, 0.0, "lin"),
                (25, 0.0, "lin"),
                (28, 18.0, "out"),
                (31, 0.0, "in"),
                (51, 0.0, "lin"),
            ],
        )
    )
    stride_heel_r = float(
        eval_curve(
            f,
            [
                (0, 0.0, "lin"),
                (14, 0.0, "lin"),
                (18, 12.0, "io3"),
                (22, 0.0, "out"),
                (51, 0.0, "lin"),
            ],
        )
    )
    foot_l_x = clamp(-(root_pitch + thigh_l_x + shin_l_x) + air_toe, -40.0, 40.0)
    foot_r_x = clamp(-(root_pitch + thigh_r_x + shin_r_x) + air_toe + stride_heel_r, -40.0, 40.0)

    # Objetivo de la espada en espacio RELATIVO AL CUERPO (Spine):
    # - grip_rel: posición de Hand.R relativa al origen de Spine (0, 0, 5.4)
    # - weapon_dir_rel: dirección hacia la punta de la Kubikiribōchō
    # - blade_up_rel: dirección del lomo de la hoja (opuesto al filo)
    grip_rel: Vector = eval_curve(
        f,
        [
            (0, Vector((-0.65, -2.05, 0.25)), "lin"),
            (12, Vector((-2.65, -0.95, 0.35)), "io3"),   # Atrás-derecha cargada (brazos más abiertos)
            (18, Vector((-2.70, -0.70, 0.25)), "in"),    # Sigue rezagada sin doblar codo de más
            (21, Vector((-0.45, -2.20, 0.35)), "in"),    # Arranca el barrido horizontal
            (24, Vector((1.75, -1.90, 0.45)), "out"),    # Cruzando a la izquierda
            (27, Vector((1.05, -1.60, 1.55)), "io3"),    # Elevando por el giro 360°
            (31, Vector((-0.15, -1.35, 2.35)), "io3"),   # Arriba sobre la cabeza (despejado de la cara)
            (36, Vector((-0.25, -2.40, 1.20)), "in3"),   # Remate al suelo (punta ~Z=-0.6)
            (41, Vector((-0.25, -2.40, 1.15)), "lin"),   # Hold clavado
            (45, Vector((-1.25, -1.75, 1.20)), "out"),   # Arrancando hacia arriba-derecha
            (51, Vector((-2.45, -1.25, 1.48)), "io3"),   # Mano derecha sosteniendo al hombro (extensión limpia)
        ],
    )  # type: ignore[assignment]

    weapon_dir_rel: Vector = eval_curve(
        f,
        [
            (0, Vector((0.35, -0.92, -0.18)), "lin"),
            (12, Vector((-0.76, 0.62, 0.16)), "io3"),    # Hoja atrás-derecha sin tocar la espalda
            (18, Vector((-0.80, 0.58, 0.14)), "in"),     # Arrastrada atrás por inercia
            (21, Vector((-0.90, -0.43, 0.04)), "in"),    # Barrido lado derecho
            (24, Vector((0.92, -0.38, 0.08)), "out"),    # Barrido completado a la izquierda
            (27, Vector((0.62, 0.32, 0.72)), "io3"),     # Sube en espiral
            (31, Vector((0.02, 0.35, 0.93)), "io3"),     # Vertical cargada sobre la cabeza
            (36, Vector((0.02, -0.89, -0.45)), "in3"),   # Clavada hacia adelante-abajo (punta visible)
            (41, Vector((0.02, -0.89, -0.45)), "lin"),   # Firme en el suelo
            (45, Vector((-0.38, -0.20, 0.90)), "out"),   # Levantando la hoja
            (51, Vector((-0.26, 0.89, 0.37)), "io3"),    # Descansando sobre hombro derecho sin tocar cuello
        ],
    )  # type: ignore[assignment]

    # Dirección del lomo (filo = -blade_up_rel)
    blade_up_rel: Vector = eval_curve(
        f,
        [
            (0, Vector((0.0, 0.0, 1.0)), "lin"),
            (12, Vector((-0.78, -0.25, 0.56)), "io3"),   # Filo orientado para cortar de derecha a izquierda
            (18, Vector((-0.88, -0.15, 0.45)), "lin"),
            (21, Vector((0.0, 0.20, 0.98)), "in"),       # Giro plano horizontal (filo hacia -Y/adelante)
            (24, Vector((-0.25, 0.15, 0.96)), "out"),
            (27, Vector((-0.35, -0.35, 0.86)), "io3"),
            (31, Vector((0.0, -0.82, 0.57)), "io3"),     # Filo adelante para corte vertical
            (36, Vector((0.0, 0.74, 0.67)), "in3"),      # Filo mirando abajo-adelante en el suelo
            (41, Vector((0.0, 0.74, 0.67)), "lin"),
            (45, Vector((0.15, 0.90, 0.40)), "out"),
            (51, Vector((-0.35, 0.40, 0.84)), "io3"),    # Hoja apoyada de plano/lomo en el hombro
        ],
    )  # type: ignore[assignment]

    # Factor de agarre a dos manos (1 = ambas manos en la empuñadura, 0 = izquierda libre)
    two_hand_weight = float(
        eval_curve(
            f,
            [
                (0, 0.55, "lin"),
                (8, 1.0, "io3"),
                (41, 1.0, "lin"),
                (46, 0.25, "out"),
                (51, 0.0, "io3"),
            ],
        )
    )

    # Despegue temporal permitido en el aire durante el giro 360°
    is_airborne = 1.0 if 25.5 <= f <= 30.5 else 0.0
    air_boost = float(
        eval_curve(
            f,
            [
                (0, 0.0, "lin"),
                (25, 0.0, "lin"),
                (28, 0.95, "out"),
                (31, 0.0, "in"),
                (51, 0.0, "lin"),
            ],
        )
    )

    # Movimientos secundarios (paño/cabello)
    mantle_x = float(
        eval_curve(
            f,
            [
                (0, 4.0, "lin"),
                (12, -14.0, "io3"),
                (18, -32.0, "in"),
                (24, -22.0, "out"),
                (31, -36.0, "io3"),
                (36, 18.0, "in3"),
                (41, 10.0, "lin"),
                (51, -4.0, "io3"),
            ],
        )
    )
    mane_x = mantle_x * 0.65

    return {
        "root_loc": Vector((root_x, root_y, root_z_off)),
        "root_q": euler_world_q(root_pitch, root_roll, root_yaw),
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
        "mane_q": euler_world_q(mane_x, -spine_yaw * 0.25, 0.0),
        "is_airborne": is_airborne,
        "air_boost": air_boost,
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
    blade_len = orient_and_rebind_cleaver(rig)

    bones = rig.data.bones
    pb = rig.pose.bones
    basis = {b.name: b.matrix_local.to_quaternion() for b in bones}
    rest_dirs = {b.name: (b.tail_local - b.head_local).normalized() for b in bones}
    rest_ups = {b.name: b.z_axis.normalized() for b in bones}

    len_ua_r = (bones["UpperArm.R"].tail_local - bones["UpperArm.R"].head_local).length
    len_fa_r = (bones["Forearm.R"].tail_local - bones["Forearm.R"].head_local).length
    len_ua_l = (bones["UpperArm.L"].tail_local - bones["UpperArm.L"].head_local).length
    len_fa_l = (bones["Forearm.L"].tail_local - bones["Forearm.L"].head_local).length

    # Mallas de sandalias para contacto preciso con Z=0
    foot_objs = [o for o in (bpy.data.objects.get("Sandal.L"), bpy.data.objects.get("Sandal.R")) if o]

    def set_bone_world_q(
        name: str,
        world_delta_q: Quaternion,
        prev_local: Dict[str, Quaternion],
        world_deltas: Dict[str, Quaternion],
    ) -> Quaternion:
        """Asigna rotación delta exacta en espacio mundo descontando el delta del padre."""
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

    # Asegurar que todos los huesos usen cuaterniones y pose limpia
    for b in pb:
        b.rotation_mode = "QUATERNION"
        b.location = Vector((0.0, 0.0, 0.0))
        b.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))

    prev_local: Dict[str, Quaternion] = {}
    prev_arm_dir: Dict[str, Vector] = {}
    prev_arm_q: Dict[str, Quaternion] = {}

    def solve_arm_q(bone_name: str, target_dir: Vector, pole_dir: Vector) -> Quaternion:
        """Orienta brazos con transporte paralelo continuo para evitar torsiones en poses altas."""
        td = target_dir.normalized()
        if bone_name not in prev_arm_q:
            # Frame 0: alineación limpia respecto al plano del brazo sin gimbal flip
            q = aim_bone_world_q(rest_dirs[bone_name], td, rest_ups[bone_name], pole_dir)
        else:
            q_step = prev_arm_dir[bone_name].rotation_difference(td)
            q = (q_step @ prev_arm_q[bone_name]).normalized()
        prev_arm_dir[bone_name] = td
        prev_arm_q[bone_name] = q
        return q
    root_rest_pos = bones["Root"].head_local.copy()
    spine_origin_rest = Vector((0.0, 0.0, 5.4))
    left_shoulder_local = bones["UpperArm.L"].head_local - bones["Spine"].head_local
    right_shoulder_local = bones["UpperArm.R"].head_local - bones["Spine"].head_local

    # Pose relajada del brazo izquierdo al final (espada apoyada en hombro)
    relaxed_l_target_rel = Vector((2.65, -0.35, -1.55))

    for frame in range(FRAME_START, FRAME_END + 1):
        sc.frame_set(frame)
        st = build_attack_pose(frame, blade_len)
        wd: Dict[str, Quaternion] = {}

        root_q: Quaternion = st["root_q"]  # type: ignore[assignment]
        spine_delta_q: Quaternion = st["spine_q"]  # type: ignore[assignment]
        spine_world_q = (root_q @ spine_delta_q).normalized()

        # Aplicar Root primero (ubicación en espacio local de hueso Root)
        root_loc_w: Vector = st["root_loc"]  # type: ignore[assignment]
        pb["Root"].location = basis["Root"].inverted() @ root_loc_w
        set_bone_world_q("Root", root_q, prev_local, wd)

        # Columna, cabeza, piernas y secundarios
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

        # Calcular posiciones mundo de hombros y objetivos de agarre de la espada
        spine_head_w = rig.matrix_world @ pb["Spine"].head
        shoulder_r_w = rig.matrix_world @ pb["UpperArm.R"].head
        shoulder_l_w = rig.matrix_world @ pb["UpperArm.L"].head

        grip_rel: Vector = st["grip_rel"]  # type: ignore[assignment]
        weapon_dir_rel: Vector = st["weapon_dir_rel"]  # type: ignore[assignment]
        blade_up_rel: Vector = st["blade_up_rel"]  # type: ignore[assignment]
        two_hand_w: float = st["two_hand_weight"]  # type: ignore[assignment]

        # Dirección del arma relativa al rumbo horizontal (Root Yaw), no al cabeceo del torso,
        # para garantizar ángulos precisos respecto al suelo en tajos, giro 360° y clavado vertical.
        yaw_angle_rad = root_q.to_euler("XYZ").z
        # Para preservar continuidad tras el giro 360° usamos el yaw del vector -Y de Spine
        f_spine = (spine_world_q @ Vector((0.0, -1.0, 0.0)))
        f_flat = Vector((f_spine.x, f_spine.y, 0.0))
        if f_flat.length > 1e-4:
            f_flat.normalize()
            yaw_q = Vector((0.0, -1.0, 0.0)).rotation_difference(f_flat)
        else:
            yaw_q = Quaternion((0.0, 0.0, 1.0), yaw_angle_rad)

        chest_offset_w = spine_world_q @ Vector((0.0, 0.0, 1.43))
        grip_r_target_w = spine_head_w + chest_offset_w + (spine_world_q @ grip_rel)
        weapon_dir_w = (yaw_q @ weapon_dir_rel).normalized()
        blade_up_w = (yaw_q @ blade_up_rel).normalized()

        # En F36..F41 mantener la espada clavada limpiamente en el suelo (solo la punta enterrada)
        if 35 <= frame <= 42:
            weapon_dir_w = (yaw_q @ Vector((0.02, -0.89, -0.45))).normalized()
            blade_up_w = (yaw_q @ Vector((0.0, -0.45, 0.89))).normalized()

        # IK para brazo derecho (agarre principal) — transporte paralelo continuo sin torsión
        pole_r_w = spine_world_q @ Vector((-0.85, 0.55, -0.45))
        elbow_r_w, hand_r_w = solve_two_bone_ik_world(shoulder_r_w, grip_r_target_w, len_ua_r, len_fa_r, pole_r_w, min_ratio=0.78)
        ua_r_dir = (elbow_r_w - shoulder_r_w).normalized()
        fa_r_dir = (hand_r_w - elbow_r_w).normalized()
        ua_r_q = solve_arm_q("UpperArm.R", ua_r_dir, pole_r_w)
        # El antebrazo parte de la orientación del brazo superior + solo el doblez limpio de codo
        fa_r_q = (ua_r_dir.rotation_difference(fa_r_dir) @ ua_r_q).normalized()
        set_bone_world_q("UpperArm.R", ua_r_q, prev_local, wd)
        set_bone_world_q("Forearm.R", fa_r_q, prev_local, wd)
        set_bone_world_q("Hand.R", fa_r_q, prev_local, wd)

        # IK para brazo izquierdo (agarre secundario en el mango detrás de Hand.R)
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

        # Orientar el hueso `Weapon` como delta desde su pose neutra (-Y adelante, +Z lomo)
        weapon_target_q = aim_bone_world_q(
            Vector((0.0, -1.0, 0.0)),
            weapon_dir_w,
            Vector((0.0, 0.0, 1.0)),
            blade_up_w,
        )
        set_bone_world_q("Weapon", weapon_target_q, prev_local, wd)

        bpy.context.view_layer.update()

        # Ajustar contacto de pies con Z=0 (en el aire durante giro 360° se respeta air_boost)
        if foot_objs:
            min_z = compute_foot_min_z(foot_objs)
            desired_z = float(st["air_boost"])
            shift_z = desired_z - min_z
            pb["Root"].location = basis["Root"].inverted() @ (root_loc_w + Vector((0.0, 0.0, shift_z)))
            bpy.context.view_layer.update()

        # Guardar keyframes en todos los huesos
        for b in pb:
            b.keyframe_insert(data_path="rotation_quaternion", frame=frame)
        pb["Root"].keyframe_insert(data_path="location", frame=frame)

        if frame in (0, 10, 17, 22, 31, 36, 50):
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

    # Pose markers útiles para sincronización de VFX/hitboxes en Roblox
    for mframe, mname in ((12, "PrepPeak"), (21, "HitSlash1"), (31, "SpinPeak"), (36, "HitSlam2")):
        pm = action.pose_markers.new(mname)
        pm.frame = mframe

    # Empaquetar texturas para que el FBX lleve todo incrustado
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

    # Exportar FBX con las mismas convenciones de Zabuza (`MotionManifest.json`)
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
