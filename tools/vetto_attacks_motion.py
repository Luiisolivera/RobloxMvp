"""Definición de los 3 ataques firma de Vetto (Paso 2 — exactos según diseño).

1. Attack_BeastMagic     — Magia de Bestia (aura animal + zarpazo brutal tipo katana de Yami)
2. Attack_CurseGrip      — Maldición al contacto (aplastamiento doble que maldice brazos)
3. Attack_MythicalBeast  — Magia de Bestia Mítica / Demoníaca (tercer ojo, 2 círculos de runas + ráfagas)

Reutiliza la biblioteca paramétrica del Paso 1 (`miniboss_base_motion.py`) y mantiene
el mismo rig de 22 huesos, 30 FPS, frente hacia -Y y altura de 10 studs.
"""
from __future__ import annotations

from dataclasses import dataclass
from typing import Callable, Dict, List, Tuple

from mathutils import Quaternion, Vector

from miniboss_base_motion import (
    ARCHETYPE_PROFILES,
    FPS,
    _pose_dict_to_rot,
    make_rest_pose,
    pose_from,
    sample_keys,
)


@dataclass(frozen=True)
class AttackSpec:
    name: str
    display_name: str
    priority: str  # "Action2" | "Action3" | "Action4"
    frames: int  # Intervalos; se hornean frames+1 (1..frames+1)
    events: Tuple[Tuple[int, str], ...]
    sample_frame: int
    hitbox_anchors: Tuple[str, ...]
    vfx_notes: str
    description: str


ATTACK_SPECS: Tuple[AttackSpec, ...] = (
    AttackSpec(
        name="Attack_BeastMagic",
        display_name="Garra de Oso",
        priority="Action2",
        frames=56,
        events=(
            (9, "CargaAura"),
            (19, "Telegraph"),
            (32, "Golpe"),
            (46, "Disipacion"),
        ),
        sample_frame=33,
        hitbox_anchors=("FX_Fist.R", "FX_Fist.L", "FX_Torso", "FX_Foot.L"),
        vfx_notes="Aura de llama marrón en brazo derecho (cuadros 1-3) + tres marcas de garra paralelas marrón/dorado y chispas en Golpe (cuadros 5-8).",
        description="Garra de Oso: carga de llama marrón en brazo derecho y zarpazo frontal corto de tres marcas de energía.",
    ),
    AttackSpec(
        name="Attack_CurseGrip",
        display_name="Maldición al Contacto",
        priority="Action3",
        frames=52,
        events=(
            (10, "CurseCharge"),
            (19, "LungeGrab"),
            (23, "CrushImpact"),
            (35, "CurseSeal"),
            (43, "Release"),
        ),
        sample_frame=26,
        hitbox_anchors=("FX_Fist.L", "FX_Fist.R", "FX_Torso"),
        vfx_notes="Niebla/sellos oscuros en FX_Fist.L/R que estallan al cerrar el agarre en CrushImpact y CurseSeal.",
        description="Aplasta y maldice los brazos del objetivo con un agarre doble frontal cargado de energía maldita.",
    ),
    AttackSpec(
        name="Attack_MythicalBeast",
        display_name="Magia de Bestia Mítica",
        priority="Action4",
        frames=70,
        events=(
            (10, "ThirdEyeOpen"),
            (22, "RuneCircles"),
            (34, "ChargePeak"),
            (38, "BeamUnleash"),
            (46, "BlastPulse"),
            (56, "Settle"),
        ),
        sample_frame=39,
        hitbox_anchors=("FX_Fist.L", "FX_Fist.R", "FX_Torso"),
        vfx_notes="Aura demoníaca + tercer ojo (FX_Torso), 2 círculos de runas en FX_Fist.L/R y ráfagas de energía.",
        description="Con el tercer ojo abierto, genera dos círculos de runas y lanza ráfagas de energía maligna.",
    ),
)

ATTACK_MAP: Dict[str, AttackSpec] = {spec.name: spec for spec in ATTACK_SPECS}


def _build_attack_guides(profile_name: str = "beast_brawler") -> Dict[str, List[Tuple[float, List[float], str]]]:
    profile = ARCHETYPE_PROFILES[profile_name]
    rest = make_rest_pose(profile)
    p = lambda **kw: pose_from(rest, **kw)
    R = pose_from(rest)

    return {
        # 1. Garra de Oso (56f): 8 cuadros fieles a la lámina guía
        #    1: guardia combate -> 2: chispas/llama naciente -> 3: impulso lento atrás ->
        #    4: giro explosivo -> 5: Golpe (impacto) -> 6: remate ascendente -> 7: disipación -> 8: guardia
        "Attack_BeastMagic": [
            # Cuadro 1: posición de combate base (Idle_Combat)
            (0, R, "smooth"),
            # Cuadro 2: flexión sutil, giro ligero a la derecha, llama marrón empieza a crecer en brazo derecho
            (8, p(
                pelvis_y=-14, lean=16, yaw=-14, roll=4,
                head_p=-8, head_y=12,
                tl_x=-22, kl=32, fl_x=-10,
                tr_x=10, kr=28, fr_x=-30,
                dl=46, sl=26, el=54, twl=-10,
                dr=54, sr=-30, er=60, twr=14,
                slide=0.08, mane_x=4, tabard_x=-14, drape_flare=8,
            ), "smooth"),
            # Cuadro 3a: impulso lento y claro hacia atrás (llega a la torsión cargada)
            (18, p(
                pelvis_y=-26, lean=14, yaw=-40, roll=10,
                head_p=-10, head_y=38, head_r=-6,
                tl_x=-26, kl=40, fl_x=-14,
                tr_x=18, kr=36, fr_x=-42,
                dl=48, sl=34, el=58, twl=-16,
                dr=44, sr=-72, er=58, twr=28, flr=16,
                slide=0.22, sway=-0.08, mane_x=-14, tabard_x=-18, drape_flare=14,
            ), "out"),
            # Cuadro 3b: retención/carga profunda para que el jugador lea el ataque y esquive
            (23, p(
                pelvis_y=-28, lean=16, yaw=-44, roll=11,
                head_p=-11, head_y=42, head_r=-7,
                tl_x=-28, kl=44, fl_x=-16,
                tr_x=20, kr=40, fr_x=-44,
                dl=48, sl=36, el=60, twl=-18,
                dr=42, sr=-80, er=62, twr=32, flr=18,
                slide=0.26, sway=-0.10, mane_x=-18, tabard_x=-20, drape_flare=16,
            ), "smooth"),
            # Cuadro 4: el cuerpo gira explosivamente y el puño derecho sale disparado hacia adelante (Blender frame 29)
            (28, p(
                pelvis_y=14, lean=26, yaw=20, roll=-6,
                head_p=-14, head_y=-16, head_r=4,
                tl_x=-32, kl=42, fl_x=-10,
                tr_x=18, kr=22, fr_x=-34,
                dl=48, sl=-44, el=54, twl=-8,
                dr=58, sr=76, er=20, twr=-18, flr=-12,
                lift=0.04, slide=-0.24, sway=0.06, mane_x=18, tabard_x=-24, drape_flare=16,
            ), "out"),
            # Cuadro 5: IMPACTO (Golpe en Blender frame 32 -> guía f=31)
            (31, p(
                pelvis_y=24, lean=28, yaw=36, roll=-10,
                head_p=-16, head_y=-30, head_r=7,
                tl_x=-36, kl=44, fl_x=-8,
                tr_x=22, kr=18, fr_x=-34,
                dl=46, sl=-56, el=54, twl=-6,
                dr=54, sr=106, er=14, twr=-26, flr=-18,
                lift=0.06, slide=-0.38, sway=0.12, mane_x=26, tabard_x=-28, drape_flare=18,
            ), "in"),
            # Cuadro 6: remate alto del zarpazo atravesando el plano frontal (Blender frame 37 -> guía f=36)
            (36, p(
                pelvis_y=30, lean=24, yaw=44, roll=-12,
                head_p=-14, head_y=-36, head_r=8,
                tl_x=-38, kl=46, fl_x=-8,
                tr_x=24, kr=16, fr_x=-36,
                dl=44, sl=-62, el=44, twl=-4,
                dr=44, sr=132, er=12, twr=-32, flr=-22,
                slide=-0.42, sway=0.14, mane_x=30, tabard_x=-30, drape_flare=18,
            ), "out"),
            # Cuadro 7: disipación de marcas e inicio de recuperación hacia la guardia
            (46, p(
                pelvis_y=4, lean=16, yaw=12, roll=-4,
                head_p=-10, head_y=-10, head_r=2,
                tl_x=-24, kl=32, fl_x=-8,
                tr_x=10, kr=24, fr_x=-28,
                dl=48, sl=20, el=50, twl=-8,
                dr=52, sr=18, er=52, twr=-6,
                slide=-0.14, sway=0.04, mane_x=10, tabard_x=-14, drape_flare=8,
            ), "smooth"),
            # Cuadro 8: retorno limpio a postura normal (Idle_Combat)
            (56, R, "smooth"),
        ],
        # 2. Maldición al contacto (52f): carga oscura con brazos abiertos -> embestida -> aplastamiento doble -> sello maldito -> suelta
        "Attack_CurseGrip": [
            (0, R, "smooth"),
            # Carga de energía maldita en ambos puños/garras abiertos hacia fuera
            (10, p(
                pelvis_y=0, lean=16, yaw=0, roll=0,
                head_p=-12, head_y=0,
                tl_x=-28, tl_y=10, kl=48, fl_x=-20,
                tr_x=-18, tr_y=-10, kr=46, fr_x=-26,
                dl=14, sl=-8, el=56, twl=16, fll=-28,
                dr=14, sr=-8, er=56, twr=16, flr=-28,
                slide=0.14, mane_x=6, tabard_x=-18, drape_flare=12,
            ), "out"),
            # Embestida frontal con los brazos bien abiertos listos para atrapar
            (19, p(
                pelvis_y=0, lean=28, yaw=0, roll=0,
                head_p=-20, head_y=0,
                tl_x=-38, tl_y=10, kl=46, fl_x=-8,
                tr_x=20, tr_y=-10, kr=20, fr_x=-36,
                dl=34, sl=44, el=38, twl=10, fll=-34,
                dr=34, sr=44, er=38, twr=10, flr=-34,
                lift=0.20, slide=-0.30, mane_x=22, tabard_x=-28, drape_flare=16,
            ), "in"),
            # Aplastamiento doble hacia el centro (crush de brazos)
            (23, p(
                pelvis_y=0, lean=36, yaw=0, roll=0,
                head_p=-24, head_y=0,
                tl_x=-40, tl_y=10, kl=54, fl_x=-14,
                tr_x=18, tr_y=-10, kr=26, fr_x=-38,
                dl=54, sl=94, el=34, twl=-22, fll=28,
                dr=54, sr=94, er=34, twr=-22, flr=28,
                slide=-0.42, mane_x=28, tabard_x=-34, drape_flare=18,
            ), "in"),
            # Retención de aplastamiento bajando el peso (CurseSeal)
            (35, p(
                pelvis_y=0, lean=42, yaw=0, roll=0,
                head_p=-26, head_y=0,
                tl_x=-44, tl_y=10, kl=66, fl_x=-22,
                tr_x=-32, tr_y=-10, kr=64, fr_x=-32,
                dl=66, sl=82, el=28, twl=-26, fll=32,
                dr=66, sr=82, er=28, twr=-26, flr=32,
                slide=-0.44, mane_x=20, tabard_x=-32, drape_flare=14,
            ), "smooth"),
            # Suelta/sacudida de brazos liberando la maldición
            (43, p(
                pelvis_y=0, lean=14, yaw=0, roll=0,
                head_p=-10, head_y=0,
                tl_x=-24, kl=34, fl_x=-10,
                tr_x=-8, kr=30, fr_x=-22,
                dl=34, sl=26, el=48, twl=0, fll=-18,
                dr=34, sr=26, er=48, twr=0, flr=-18,
                slide=-0.16, mane_x=4, tabard_x=-14, drape_flare=10,
            ), "out"),
            (52, R, "smooth"),
        ],
        # 3. Magia de Bestia Mítica / Demoníaca (70f): tercer ojo -> 2 círculos de runas -> carga -> ráfaga doble -> pulso -> asentamiento
        "Attack_MythicalBeast": [
            (0, R, "smooth"),
            # Despertar del tercer ojo: se yergue, pecho abierto y cabeza hacia atrás
            (10, p(
                pelvis_y=0, lean=-14, yaw=0, roll=0,
                head_p=-26, head_y=0,
                tl_x=-22, tl_y=10, kl=36, fl_x=-14,
                tr_x=-14, tr_y=-10, kr=34, fr_x=-20,
                dl=22, sl=-24, el=64, twl=20, fll=-18,
                dr=22, sr=-24, er=64, twr=20, flr=-18,
                slide=0.10, mane_x=-26, tabard_x=-10, drape_flare=16,
            ), "out"),
            # Invocación de los 2 círculos de runas (brazos extendidos en cruz frontal)
            (22, p(
                pelvis_y=0, lean=-6, yaw=0, roll=0,
                head_p=-16, head_y=0,
                tl_x=-26, tl_y=12, kl=42, fl_x=-16,
                tr_x=-18, tr_y=-12, kr=40, fr_x=-22,
                dl=14, sl=66, el=18, twl=-8, fll=-28,
                dr=14, sr=66, er=18, twr=-8, flr=-28,
                slide=0.16, mane_x=-16, tabard_x=-16, drape_flare=20,
            ), "smooth"),
            # Carga máxima antes de disparar (compresión trasera)
            (34, p(
                pelvis_y=0, lean=-16, yaw=0, roll=0,
                head_p=-20, head_y=0,
                tl_x=-30, tl_y=12, kl=52, fl_x=-22,
                tr_x=-22, tr_y=-12, kr=50, fr_x=-28,
                dl=8, sl=-38, el=84, twl=22, fll=-16,
                dr=8, sr=-38, er=84, twr=22, flr=-16,
                slide=0.26, mane_x=-30, tabard_x=-22, drape_flare=22,
            ), "smooth"),
            # Descarga de ráfagas de energía maligna (ambos brazos al frente en paralelo)
            (38, p(
                pelvis_y=0, lean=26, yaw=0, roll=0,
                head_p=-18, head_y=0,
                tl_x=-36, tl_y=12, kl=48, fl_x=-12,
                tr_x=18, tr_y=-12, kr=24, fr_x=-42,
                dl=62, sl=104, el=6, twl=-20, fll=10,
                dr=62, sr=104, er=6, twr=-20, flr=10,
                slide=-0.32, mane_x=34, tabard_x=-38, drape_flare=24,
            ), "in"),
            # Segundo pulso de energía (ligero retroceso de fuerza)
            (46, p(
                pelvis_y=0, lean=20, yaw=0, roll=0,
                head_p=-14, head_y=0,
                tl_x=-34, tl_y=12, kl=46, fl_x=-12,
                tr_x=16, tr_y=-12, kr=26, fr_x=-42,
                dl=58, sl=98, el=12, twl=-18, fll=12,
                dr=58, sr=98, er=12, twr=-18, flr=12,
                slide=-0.26, mane_x=28, tabard_x=-32, drape_flare=20,
            ), "out"),
            # Asentamiento de aura mítica
            (56, p(
                pelvis_y=-4, lean=14, yaw=4, roll=-1,
                head_p=-8, head_y=-4,
                tl_x=-22, kl=32, fl_x=-10,
                tr_x=8, kr=24, fr_x=-30,
                dl=46, sl=42, el=48,
                dr=46, sr=18, er=52,
                slide=-0.08, mane_x=8, tabard_x=-14, drape_flare=10,
            ), "smooth"),
            (70, R, "smooth"),
        ],
    }


def build_attack_sampler(profile_name: str = "beast_brawler") -> Callable[[str, float], Tuple[Dict[str, Quaternion], Vector]]:
    guides = _build_attack_guides(profile_name)

    def sample(name: str, f: float) -> Tuple[Dict[str, Quaternion], Vector]:
        ks = guides[name]
        d = sample_keys(ks, f)
        prev = sample_keys(ks, max(0.0, f - 3.5))
        lag = (prev["lean"] - d["lean"]) * 0.36
        return _pose_dict_to_rot(d, lag=lag)

    return sample
