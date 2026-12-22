"""Biblioteca paramétrica de movimientos base reutilizables para Minibosses.

Separa estrictamente la locomoción, movilidad y estados (Paso 1) de los ataques
firma (Paso 2). No contiene ningún ataque.

Convenciones del esqueleto (Blender, 30 FPS):
- Frente del personaje hacia -Y, arriba +Z, izquierda del personaje (.L) +X.
- X(+a): inclina +Z -> -Y (hacia delante) / -Z -> +Y (hacia atrás).
- Y(+a): inclina +Z -> +X (hacia .L) / +X -> -Z (baja brazo .L).
- Z(+a): gira -Y -> +X (hacia la izquierda).
"""
from __future__ import annotations

from dataclasses import dataclass, field
from math import cos, pi, radians as rad, sin
from typing import Callable, Dict, List, Tuple

from mathutils import Quaternion, Vector

FPS = 30


@dataclass(frozen=True)
class ArchetypeProfile:
    """Perfil paramétrico para reutilizar los mismos clips en distintos minibosses."""

    name: str
    speed_scale: float = 1.0
    lean_bias: float = 0.0
    crouch_bias: float = 0.0
    arm_spread: float = 0.0
    aggression: float = 1.0
    guard_asym: float = 1.0


ARCHETYPE_PROFILES: Dict[str, ArchetypeProfile] = {
    "beast_brawler": ArchetypeProfile(
        name="beast_brawler",
        speed_scale=1.0,
        lean_bias=2.0,
        crouch_bias=3.0,
        arm_spread=2.0,
        aggression=1.15,
        guard_asym=1.0,
    ),
    "heavy_juggernaut": ArchetypeProfile(
        name="heavy_juggernaut",
        speed_scale=0.82,
        lean_bias=1.0,
        crouch_bias=2.0,
        arm_spread=5.0,
        aggression=0.9,
        guard_asym=0.7,
    ),
    "agile_stalker": ArchetypeProfile(
        name="agile_stalker",
        speed_scale=1.18,
        lean_bias=4.0,
        crouch_bias=6.0,
        arm_spread=-3.0,
        aggression=1.25,
        guard_asym=1.2,
    ),
    "female_graceful": ArchetypeProfile(
        name="female_graceful",
        speed_scale=1.05,
        lean_bias=0.0,
        crouch_bias=0.0,
        arm_spread=0.0,
        aggression=1.0,
        guard_asym=0.5,
    ),
    "shinobi_agile": ArchetypeProfile(
        name="shinobi_agile",
        speed_scale=1.15,
        lean_bias=0.0,
        crouch_bias=0.0,
        arm_spread=0.0,
        aggression=1.1,
        guard_asym=0.4,
    ),
}


@dataclass(frozen=True)
class ClipSpec:
    """Metadatos de un clip reutilizable del catálogo base."""

    name: str
    category: str  # "Locomotion" | "Mobility" | "State"
    priority: str  # "Idle" | "Movement" | "Action" | "Action2" | "Action3" | "Action4"
    frames: int  # Número de intervalos; se hornean frames+1 (1..frames+1)
    looped: bool
    events: Tuple[Tuple[int, str], ...] = ()
    description: str = ""
    sample_frame: int = 1  # Frame representativo para la hoja de poses


CLIP_SPECS: Tuple[ClipSpec, ...] = (
    ClipSpec(
        name="Idle_Combat",
        category="Locomotion",
        priority="Idle",
        frames=96,
        looped=True,
        events=(),
        description="Guardia bestial asimétrica con respiración marcada y acecho.",
        sample_frame=24,
    ),
    ClipSpec(
        name="Walk_Stalk",
        category="Locomotion",
        priority="Movement",
        frames=40,
        looped=True,
        events=((1, "StepL"), (21, "StepR")),
        description="Acecho pesado con contra-rotación de hombros y guardia activa.",
        sample_frame=10,
    ),
    ClipSpec(
        name="Run_Predator",
        category="Locomotion",
        priority="Movement",
        frames=24,
        looped=True,
        events=((1, "StepL"), (13, "StepR")),
        description="Carrera depredadora inclinada hacia delante con fase corta de vuelo.",
        sample_frame=7,
    ),
    ClipSpec(
        name="Strafe_Left",
        category="Locomotion",
        priority="Movement",
        frames=30,
        looped=True,
        events=((1, "StepL"), (16, "StepR")),
        description="Desplazamiento lateral izquierdo rodeando al jugador sin bajar la guardia.",
        sample_frame=8,
    ),
    ClipSpec(
        name="Strafe_Right",
        category="Locomotion",
        priority="Movement",
        frames=30,
        looped=True,
        events=((1, "StepR"), (16, "StepL")),
        description="Desplazamiento lateral derecho simétrico manteniendo frente y guardia.",
        sample_frame=8,
    ),
    ClipSpec(
        name="Dash_Burst",
        category="Mobility",
        priority="Action",
        frames=30,
        looped=False,
        events=((3, "Anticipate"), (7, "Burst"), (19, "Brake")),
        description="Impulso explosivo frontal (no ataque) para cerrar distancia.",
        sample_frame=13,
    ),
    ClipSpec(
        name="Backstep_Evade",
        category="Mobility",
        priority="Action",
        frames=26,
        looped=False,
        events=((5, "Leap"), (17, "Land")),
        description="Salto táctico hacia atrás en guardia defensiva.",
        sample_frame=11,
    ),
    ClipSpec(
        name="Turn_Left",
        category="Mobility",
        priority="Movement",
        frames=18,
        looped=False,
        events=((6, "Pivot"), (13, "Plant")),
        description="Giro de combate 90° a la izquierda con cambio de peso.",
        sample_frame=9,
    ),
    ClipSpec(
        name="Turn_Right",
        category="Mobility",
        priority="Movement",
        frames=18,
        looped=False,
        events=((6, "Pivot"), (13, "Plant")),
        description="Giro de combate 90° a la derecha con cambio de peso.",
        sample_frame=9,
    ),
    ClipSpec(
        name="Hit_PoiseFlinch",
        category="State",
        priority="Action2",
        frames=22,
        looped=False,
        events=((4, "Impact"), (14, "Recover")),
        description="Estremecimiento seco con aplomo/armadura sin perder la base.",
        sample_frame=5,
    ),
    ClipSpec(
        name="Stagger_Knee",
        category="State",
        priority="Action3",
        frames=68,
        looped=False,
        events=((16, "KneeDrop"), (20, "Vulnerable"), (50, "RecoverStart")),
        description="Caída sobre rodilla derecha en estado vulnerable con respiración pesada.",
        sample_frame=32,
    ),
    ClipSpec(
        name="Roar_Enrage",
        category="State",
        priority="Action3",
        frames=54,
        looped=False,
        events=((8, "Inhale"), (18, "RoarPeak"), (42, "Settle")),
        description="Rugido de fase/aggro abriendo pecho y brazos (no ataque).",
        sample_frame=22,
    ),
    ClipSpec(
        name="Death_Collapse",
        category="State",
        priority="Action4",
        frames=72,
        looped=False,
        events=((22, "Kneel"), (46, "GroundImpact"), (60, "Rest")),
        description="Derrota con peso: cae de rodillas y se desploma hacia delante.",
        sample_frame=58,
    ),
)

FEMALE_CLIP_SPECS: Tuple[ClipSpec, ...] = (
    ClipSpec(
        name="Walk_Female",
        category="Locomotion",
        priority="Movement",
        frames=40,
        looped=True,
        events=((1, "StepL"), (21, "StepR")),
        description="Caminata femenina erguida y fluida con balanceo natural de cadera, braceo suave e inercia de cabello y túnica.",
        sample_frame=11,
    ),
    ClipSpec(
        name="Run_Female",
        category="Locomotion",
        priority="Movement",
        frames=24,
        looped=True,
        events=((1, "StepL"), (13, "StepR")),
        description="Carrera femenina ágil con inclinación atlética, compresión elástica y zancada aérea estilizada.",
        sample_frame=10,
    ),
)

AGILE_MALE_CLIP_SPECS: Tuple[ClipSpec, ...] = (
    ClipSpec(
        name="Walk_Agile",
        category="Locomotion",
        priority="Movement",
        frames=40,
        looped=True,
        events=((1, "StepL"), (21, "StepR")),
        description="Caminata masculina ágil, erguida y serena para personajes no pesados (estilo shinobi/Madara).",
        sample_frame=11,
    ),
    ClipSpec(
        name="Run_Ninja",
        category="Locomotion",
        priority="Movement",
        frames=24,
        looped=True,
        events=((1, "StepL"), (13, "StepR")),
        description="Carrera ninja estilo Naruto con inclinación frontal aerodinámica, ambos brazos proyectados hacia atrás y zancada aérea ágil.",
        sample_frame=10,
    ),
)

ALL_CLIP_SPECS: Tuple[ClipSpec, ...] = CLIP_SPECS + FEMALE_CLIP_SPECS + AGILE_MALE_CLIP_SPECS
CLIP_MAP: Dict[str, ClipSpec] = {spec.name: spec for spec in ALL_CLIP_SPECS}


def clamp(v: float, lo: float = 0.0, hi: float = 1.0) -> float:
    return min(hi, max(lo, v))


def smoothstep(t: float) -> float:
    t = clamp(t)
    return t * t * (3.0 - 2.0 * t)


def ease_out_cubic(t: float) -> float:
    t = clamp(t)
    return 1.0 - (1.0 - t) ** 3


def ease_in_cubic(t: float) -> float:
    t = clamp(t)
    return t * t * t


def Q(axis: Tuple[float, float, float], deg: float) -> Quaternion:
    return Quaternion(axis, rad(deg))


def X(deg: float) -> Quaternion:
    return Q((1.0, 0.0, 0.0), deg)


def Y(deg: float) -> Quaternion:
    return Q((0.0, 1.0, 0.0), deg)


def Z(deg: float) -> Quaternion:
    return Q((0.0, 0.0, 1.0), deg)


# Vector de estado completo con control independiente por extremidad.
POSE_FIELDS: Tuple[str, ...] = (
    # Pelvis
    "pelvis_x",
    "pelvis_y",
    "pelvis_z",
    # Torso & Head
    "lean",
    "yaw",
    "roll",
    "head_p",
    "head_y",
    "head_r",
    # Pierna izquierda (.L)
    "tl_x",
    "tl_y",
    "tl_z",
    "kl",
    "fl_x",
    "fl_z",
    # Pierna derecha (.R)
    "tr_x",
    "tr_y",
    "tr_z",
    "kr",
    "fr_x",
    "fr_z",
    # Brazo izquierdo (.L)
    "dl",
    "sl",
    "el",
    "twl",
    "fll",
    # Brazo derecho (.R)
    "dr",
    "sr",
    "er",
    "twr",
    "flr",
    # Desplazamiento pelvis y secundarios
    "sway",
    "slide",
    "lift",
    "mane_x",
    "tabard_x",
    "drape_flare",
)


def make_rest_pose(profile: ArchetypeProfile) -> Dict[str, float]:
    """Pose de guardia bestial asimétrica base (lista para enlazar one-shots)."""
    asym = profile.guard_asym
    cb = profile.crouch_bias
    lb = profile.lean_bias
    sp = profile.arm_spread
    return {
        "pelvis_x": 0.0,
        "pelvis_y": -10.0 * asym,
        "pelvis_z": 0.0,
        "lean": 10.0 + lb,
        "yaw": 8.0 * asym,
        "roll": -2.0 * asym,
        "head_p": -6.0,
        "head_y": -7.0 * asym,
        "head_r": 2.0 * asym,
        # Pierna izquierda adelantada
        "tl_x": -18.0 - 0.5 * cb,
        "tl_y": 5.0,
        "tl_z": 6.0,
        "kl": 22.0 + cb,
        "fl_x": -4.0 - 0.5 * cb,
        "fl_z": 0.0,
        # Pierna derecha retrasada y abierta
        "tr_x": 6.0 - 0.3 * cb,
        "tr_y": -7.0,
        "tr_z": -10.0,
        "kr": 18.0 + cb,
        "fr_x": -24.0 - 0.7 * cb,
        "fr_z": 0.0,
        # Brazo izquierdo adelantado en guardia
        "dl": 46.0 - sp,
        "sl": 34.0,
        "el": 48.0,
        "twl": -8.0,
        "fll": 0.0,
        # Brazo derecho cargado atrás y bajo
        "dr": 48.0 - sp,
        "sr": -8.0,
        "er": 54.0,
        "twr": 6.0,
        "flr": 0.0,
        # Root motion local y secundarios
        "sway": 0.0,
        "slide": 0.0,
        "lift": 0.0,
        "mane_x": 2.0,
        "tabard_x": -8.0,
        "drape_flare": 3.0,
    }


def make_neutral_pose(profile: ArchetypeProfile) -> Dict[str, float]:
    """Pose neutra simétrica para facilitar giros o recuperación."""
    cb = profile.crouch_bias
    lb = profile.lean_bias
    return {
        **make_rest_pose(profile),
        "pelvis_y": 0.0,
        "yaw": 0.0,
        "roll": 0.0,
        "head_y": 0.0,
        "head_r": 0.0,
        "lean": 9.0 + lb,
        "tl_x": -10.0 - 0.4 * cb,
        "tl_y": 4.0,
        "tl_z": 4.0,
        "kl": 20.0 + cb,
        "fl_x": -10.0 - 0.6 * cb,
        "tr_x": -10.0 - 0.4 * cb,
        "tr_y": -4.0,
        "tr_z": -4.0,
        "kr": 20.0 + cb,
        "fr_x": -10.0 - 0.6 * cb,
        "dl": 48.0,
        "sl": 18.0,
        "el": 42.0,
        "dr": 48.0,
        "sr": 18.0,
        "er": 42.0,
    }


def pose_from(base: Dict[str, float], **overrides: float) -> List[float]:
    d = dict(base)
    for k, v in overrides.items():
        if k not in d:
            raise KeyError(f"Campo de pose desconocido: {k}")
        d[k] = float(v)
    return [d[k] for k in POSE_FIELDS]


def to_dict(vec: List[float]) -> Dict[str, float]:
    return {k: v for k, v in zip(POSE_FIELDS, vec)}


def sample_keys(
    keys: List[Tuple[float, List[float], str]] | List[Tuple[float, List[float]]],
    f: float,
) -> Dict[str, float]:
    """Interpola keyframes con easing por segmento ('smooth', 'out', 'in', 'linear')."""
    if f <= keys[0][0]:
        return to_dict(keys[0][1])
    for idx in range(len(keys) - 1):
        k0 = keys[idx]
        k1 = keys[idx + 1]
        t0, a = k0[0], k0[1]
        t1, b = k1[0], k1[1]
        mode = k1[2] if len(k1) > 2 else "smooth"
        if f <= t1:
            u = (f - t0) / max(1e-6, (t1 - t0))
            if mode == "out":
                p = ease_out_cubic(u)
            elif mode == "in":
                p = ease_in_cubic(u)
            elif mode == "linear":
                p = clamp(u)
            else:
                p = smoothstep(u)
            return to_dict([x + (y - x) * p for x, y in zip(a, b)])
    return to_dict(keys[-1][1])


def sample_periodic_keys(
    keys: List[Tuple[float, List[float]]],
    f: float,
    period: float,
) -> Dict[str, float]:
    """Interpolación Catmull-Rom periódica C1 con cierre exacto en `period`."""
    n = len(keys)
    t = f % period
    # Buscar segmento [t1, t2] que contiene a t (con wrap en period)
    idx = n - 1
    for i in range(n):
        t0 = keys[i][0]
        t1 = keys[i + 1][0] if i + 1 < n else period
        if t0 <= t < t1 or (i == n - 1 and t >= t0):
            idx = i
            break
    i0 = (idx - 1) % n
    i1 = idx
    i2 = (idx + 1) % n
    i3 = (idx + 2) % n

    t1 = keys[i1][0]
    t2 = keys[i2][0] if i2 > i1 else keys[i2][0] + period
    if t < t1:
        t += period
    span = max(1e-6, t2 - t1)
    u = clamp((t - t1) / span)
    u2 = u * u
    u3 = u2 * u

    p0 = keys[i0][1]
    p1 = keys[i1][1]
    p2 = keys[i2][1]
    p3 = keys[i3][1]

    out: List[float] = []
    for a, b, c, d in zip(p0, p1, p2, p3):
        val = 0.5 * (
            (2.0 * b)
            + (-a + c) * u
            + (2.0 * a - 5.0 * b + 4.0 * c - d) * u2
            + (-a + 3.0 * b - 3.0 * c + d) * u3
        )
        out.append(val)
    return to_dict(out)


def _mirror_pose_dict(d: Dict[str, float]) -> Dict[str, float]:
    """Espeja una pose izquierda/derecha manteniendo postura frontal."""
    m = dict(d)
    for key in ("pelvis_y", "pelvis_z", "yaw", "roll", "head_y", "head_r", "sway"):
        m[key] = -d[key]
    pairs = (
        ("tl_x", "tr_x"),
        ("tl_y", "tr_y"),
        ("tl_z", "tr_z"),
        ("kl", "kr"),
        ("fl_x", "fr_x"),
        ("fl_z", "fr_z"),
        ("dl", "dr"),
        ("sl", "sr"),
        ("el", "er"),
        ("twl", "twr"),
        ("fll", "flr"),
    )
    for lk, rk in pairs:
        m[lk] = d[rk]
        m[rk] = d[lk]
    # Invertir signos de ejes laterales (Y y Z) al intercambiar lados
    for key in ("tl_y", "tr_y", "tl_z", "tr_z", "fl_z", "fr_z", "twl", "twr", "fll", "flr"):
        m[key] = -m[key]
    return m


def _build_female_cycles(profile: ArchetypeProfile) -> Dict[str, List[Tuple[float, List[float]]]]:
    """Keyframes periódicos para Walk_Female (40f) y Run_Female (24f).

    Referencia visual: art/Gallery/MotionReferences/Fana_Caminata_Carrera.png.
    Ejes: X(-a) pierna adelante / brazo adelante via swing>0; X(+a) rodilla flex / pie punta abajo.
    """
    base = {
        **make_neutral_pose(profile),
        "pelvis_x": 0.0,
        "pelvis_y": 0.0,
        "pelvis_z": 0.0,
        "lean": 5.0,
        "yaw": 0.0,
        "roll": 0.0,
        "head_p": -4.0,
        "head_y": 0.0,
        "head_r": 0.0,
        "tl_y": 2.5,
        "tr_y": -2.5,
        "tl_z": 0.0,
        "tr_z": 0.0,
        "fl_z": 0.0,
        "fr_z": 0.0,
        "dl": 68.0,
        "dr": 68.0,
        "sl": 0.0,
        "sr": 0.0,
        "el": 22.0,
        "er": 22.0,
        "twl": 0.0,
        "twr": 0.0,
        "fll": 0.0,
        "flr": 0.0,
        "sway": 0.0,
        "slide": 0.0,
        "lift": 0.0,
        "mane_x": 6.0,
        "tabard_x": 8.0,
        "drape_flare": 3.0,
    }

    def pd(**kw: float) -> Dict[str, float]:
        d = dict(base)
        d.update(kw)
        return d

    def vec(d: Dict[str, float]) -> List[float]:
        return [d[k] for k in POSE_FIELDS]

    # Walk_Female (40f): postura erguida, balanceo suave de cadera, braceo elegante
    walk_half = [
        # f=0: Contacto izquierdo (talón adelante, pierna derecha empujando atrás)
        (0.0, pd(
            pelvis_y=-8.0, pelvis_z=-1.5, lean=5.5, yaw=7.5, roll=1.5,
            head_p=-4.5, head_y=-4.5, head_r=-1.0,
            tl_x=-29.0, kl=6.0, fl_x=11.0,
            tr_x=21.0, kr=14.0, fr_x=-15.0,
            dl=64.0, sl=-24.0, el=18.0,
            dr=64.0, sr=26.0, er=28.0,
            sway=0.0, lift=0.0, mane_x=8.5, tabard_x=14.0,
        )),
        # f=5: Down / absorción izquierda
        (5.0, pd(
            pelvis_y=-4.5, pelvis_z=-3.8, lean=6.5, yaw=4.0, roll=3.0,
            head_p=-5.5, head_y=-2.5, head_r=-2.0,
            tl_x=-18.0, kl=18.0, fl_x=-1.0,
            tr_x=14.0, kr=36.0, fr_x=-16.0,
            dl=65.0, sl=-14.0, el=20.0,
            dr=65.0, sr=16.0, er=24.0,
            sway=0.11, lift=0.0, mane_x=10.5, tabard_x=16.0,
        )),
        # f=10: Pasaje izquierdo (apoyo firme, pierna derecha recogida con gracia)
        (10.0, pd(
            pelvis_y=0.0, pelvis_z=-4.8, lean=4.5, yaw=0.0, roll=3.8,
            head_p=-3.5, head_y=0.0, head_r=-2.5,
            tl_x=-4.0, kl=8.0, fl_x=-4.0,
            tr_x=-14.0, kr=52.0, fr_x=-14.0,
            dl=64.0, sl=3.0, el=20.0,
            dr=64.0, sr=-3.0, er=20.0,
            sway=0.17, lift=0.0, mane_x=7.5, tabard_x=12.0,
        )),
        # f=15: Impulso / Up hacia contacto opuesto
        (15.0, pd(
            pelvis_y=5.0, pelvis_z=-1.5, lean=5.0, yaw=-4.5, roll=1.5,
            head_p=-4.0, head_y=3.0, head_r=-1.0,
            tl_x=12.0, kl=12.0, fl_x=-10.0,
            tr_x=-29.0, kr=20.0, fr_x=5.0,
            dl=64.0, sl=18.0, el=26.0,
            dr=64.0, sr=-16.0, er=18.0,
            sway=0.09, lift=0.0, mane_x=8.5, tabard_x=13.0,
        )),
    ]
    walk_keys: List[Tuple[float, List[float]]] = [(t, vec(d)) for t, d in walk_half]
    for t, d in walk_half:
        walk_keys.append((t + 20.0, vec(_mirror_pose_dict(d))))

    # Run_Female (24f): Contacto -> Compresión -> Impulso -> Zancada aérea (fiel a Fana_Caminata_Carrera.png)
    run_half = [
        # f=0: Contacto izquierdo
        (0.0, pd(
            pelvis_y=-11.0, pelvis_z=-2.0, lean=25.0, yaw=12.0, roll=2.5,
            head_p=-18.0, head_y=-7.0, head_r=-2.0,
            tl_x=-38.0, kl=24.0, fl_x=8.0,
            tr_x=34.0, kr=36.0, fr_x=-26.0,
            dl=58.0, sl=-44.0, el=58.0,
            dr=58.0, sr=46.0, er=92.0,
            sway=0.04, lift=0.0, mane_x=28.0, tabard_x=36.0, drape_flare=9.0,
        )),
        # f=3: Compresión izquierda (absorción elástica baja, túnica elevada atrás)
        (3.0, pd(
            pelvis_y=-5.5, pelvis_z=-3.5, lean=28.0, yaw=6.0, roll=3.2,
            head_p=-21.0, head_y=-3.5, head_r=-2.2,
            tl_x=-26.0, kl=48.0, fl_x=-20.0,
            tr_x=14.0, kr=72.0, fr_x=-24.0,
            dl=60.0, sl=-14.0, el=78.0,
            dr=60.0, sr=18.0, er=92.0,
            sway=0.10, lift=0.0, mane_x=24.0, tabard_x=42.0, drape_flare=10.0,
        )),
        # f=6: Impulso / despegue
        (6.0, pd(
            pelvis_y=3.5, pelvis_z=0.5, lean=27.0, yaw=-4.0, roll=-1.0,
            head_p=-20.0, head_y=2.5, head_r=0.5,
            tl_x=20.0, kl=16.0, fl_x=-8.0,
            tr_x=-40.0, kr=62.0, fr_x=-6.0,
            dl=58.0, sl=28.0, el=88.0,
            dr=58.0, sr=-22.0, er=66.0,
            sway=0.03, lift=0.24, mane_x=32.0, tabard_x=38.0, drape_flare=11.0,
        )),
        # f=9: Zancada aérea (máximo vuelo, pierna delantera proyectada y trasera extendida)
        (9.0, pd(
            pelvis_y=11.0, pelvis_z=2.5, lean=26.0, yaw=-12.0, roll=-2.5,
            head_p=-19.0, head_y=7.0, head_r=2.0,
            tl_x=42.0, kl=36.0, fl_x=-14.0,
            tr_x=-52.0, kr=30.0, fr_x=14.0,
            dl=58.0, sl=48.0, el=90.0,
            dr=58.0, sr=-46.0, er=58.0,
            sway=-0.04, lift=0.62, mane_x=38.0, tabard_x=40.0, drape_flare=13.0,
        )),
    ]
    run_keys: List[Tuple[float, List[float]]] = [(t, vec(d)) for t, d in run_half]
    for t, d in run_half:
        run_keys.append((t + 12.0, vec(_mirror_pose_dict(d))))

    return {
        "Walk_Female": walk_keys,
        "Run_Female": run_keys,
    }


def _build_agile_male_cycles(profile: ArchetypeProfile) -> Dict[str, List[Tuple[float, List[float]]]]:
    """Keyframes periódicos para varones ágiles no pesados: Walk_Agile (40f) y Run_Ninja (24f).

    Referencia visual: art/Gallery/MotionReferences/Madara_Caminata_Carrera.png y carrera ninja estilo Naruto.
    Ejes: X(-a) pierna adelante / brazo adelante via swing>0; X(+a) rodilla flex / pie punta abajo.
    """
    base = {
        **make_neutral_pose(profile),
        "pelvis_x": 0.0,
        "pelvis_y": 0.0,
        "pelvis_z": 0.0,
        "lean": 7.0,
        "yaw": 0.0,
        "roll": 0.0,
        "head_p": -4.5,
        "head_y": 0.0,
        "head_r": 0.0,
        "tl_y": -1.5,
        "tr_y": 1.5,
        "tl_z": 0.0,
        "tr_z": 0.0,
        "fl_z": 0.0,
        "fr_z": 0.0,
        "dl": 64.0,
        "dr": 64.0,
        "sl": 0.0,
        "sr": 0.0,
        "el": 20.0,
        "er": 20.0,
        "twl": 0.0,
        "twr": 0.0,
        "fll": 0.0,
        "flr": 0.0,
        "sway": 0.0,
        "slide": 0.0,
        "lift": 0.0,
        "mane_x": 8.0,
        "tabard_x": 12.0,
        "drape_flare": 3.0,
    }

    def pd(**kw: float) -> Dict[str, float]:
        d = dict(base)
        d.update(kw)
        return d

    def vec(d: Dict[str, float]) -> List[float]:
        return [d[k] for k in POSE_FIELDS]

    # Walk_Agile (40f): caminata erguida, serena y firme (estilo Madara/shinobi)
    walk_half = [
        # f=0: Contacto izquierdo
        (0.0, pd(
            pelvis_y=-6.0, pelvis_z=-0.8, lean=7.0, yaw=7.0, roll=0.8,
            head_p=-4.5, head_y=-4.0, head_r=-0.6,
            tl_x=-26.0, kl=8.0, fl_x=10.0,
            tr_x=20.0, kr=14.0, fr_x=-14.0,
            dl=64.0, sl=-22.0, el=18.0,
            dr=64.0, sr=24.0, er=24.0,
            sway=0.0, lift=0.0, mane_x=8.0, tabard_x=12.0,
        )),
        # f=5: Down / absorción izquierda
        (5.0, pd(
            pelvis_y=-3.5, pelvis_z=-1.4, lean=8.0, yaw=4.0, roll=1.2,
            head_p=-5.0, head_y=-2.2, head_r=-0.8,
            tl_x=-18.0, kl=18.0, fl_x=0.0,
            tr_x=14.0, kr=34.0, fr_x=-15.0,
            dl=64.0, sl=-13.0, el=20.0,
            dr=64.0, sr=14.0, er=22.0,
            sway=0.06, lift=0.0, mane_x=9.5, tabard_x=14.0,
        )),
        # f=10: Pasaje izquierdo
        (10.0, pd(
            pelvis_y=0.0, pelvis_z=-1.5, lean=6.0, yaw=0.0, roll=1.3,
            head_p=-4.0, head_y=0.0, head_r=-1.0,
            tl_x=-4.0, kl=9.0, fl_x=-5.0,
            tr_x=-12.0, kr=48.0, fr_x=-14.0,
            dl=64.0, sl=2.0, el=19.0,
            dr=64.0, sr=-2.0, er=19.0,
            sway=0.10, lift=0.0, mane_x=7.0, tabard_x=10.0,
        )),
        # f=15: Impulso / Up hacia contacto opuesto
        (15.0, pd(
            pelvis_y=3.8, pelvis_z=-0.8, lean=6.5, yaw=-4.2, roll=0.8,
            head_p=-4.2, head_y=2.5, head_r=-0.5,
            tl_x=12.0, kl=12.0, fl_x=-9.0,
            tr_x=-27.0, kr=20.0, fr_x=5.0,
            dl=64.0, sl=16.0, el=22.0,
            dr=64.0, sr=-15.0, er=18.0,
            sway=0.05, lift=0.0, mane_x=8.5, tabard_x=11.5,
        )),
    ]
    walk_keys: List[Tuple[float, List[float]]] = [(t, vec(d)) for t, d in walk_half]
    for t, d in walk_half:
        walk_keys.append((t + 20.0, vec(_mirror_pose_dict(d))))

    # Run_Ninja (24f): carrera ninja estilo Naruto (torso muy inclinado + ambos brazos atrás)
    run_half = [
        # f=0: Contacto izquierdo
        (0.0, pd(
            pelvis_y=-12.0, pelvis_z=-1.0, lean=42.0, yaw=8.0, roll=1.5,
            head_p=-36.0, head_y=-4.0, head_r=-1.0,
            tl_y=-2.0, tr_y=2.0,
            tl_x=-38.0, kl=24.0, fl_x=8.0,
            tr_x=34.0, kr=38.0, fr_x=-26.0,
            dl=52.0, sl=-56.0, el=10.0,
            dr=52.0, sr=-50.0, er=12.0,
            sway=0.03, lift=0.0, mane_x=42.0, tabard_x=48.0, drape_flare=8.0,
        )),
        # f=3: Compresión izquierda
        (3.0, pd(
            pelvis_y=-6.0, pelvis_z=-1.8, lean=45.0, yaw=4.0, roll=2.0,
            head_p=-39.0, head_y=-2.0, head_r=-1.2,
            tl_y=-2.0, tr_y=2.0,
            tl_x=-26.0, kl=52.0, fl_x=-22.0,
            tr_x=14.0, kr=78.0, fr_x=-24.0,
            dl=50.0, sl=-60.0, el=12.0,
            dr=50.0, sr=-54.0, er=12.0,
            sway=0.07, lift=0.0, mane_x=38.0, tabard_x=54.0, drape_flare=9.0,
        )),
        # f=6: Impulso / despegue
        (6.0, pd(
            pelvis_y=4.0, pelvis_z=0.5, lean=43.0, yaw=-3.0, roll=-0.8,
            head_p=-37.0, head_y=1.5, head_r=0.5,
            tl_y=-2.0, tr_y=2.0,
            tl_x=22.0, kl=18.0, fl_x=-10.0,
            tr_x=-42.0, kr=64.0, fr_x=-6.0,
            dl=52.0, sl=-52.0, el=10.0,
            dr=52.0, sr=-58.0, er=10.0,
            sway=0.02, lift=0.28, mane_x=46.0, tabard_x=51.0, drape_flare=10.0,
        )),
        # f=9: Zancada aérea ninja
        (9.0, pd(
            pelvis_y=12.0, pelvis_z=1.5, lean=42.0, yaw=-8.0, roll=-1.5,
            head_p=-36.0, head_y=4.0, head_r=1.0,
            tl_y=-2.0, tr_y=2.0,
            tl_x=44.0, kl=38.0, fl_x=-14.0,
            tr_x=-52.0, kr=32.0, fr_x=14.0,
            dl=52.0, sl=-50.0, el=8.0,
            dr=52.0, sr=-58.0, er=10.0,
            sway=-0.03, lift=0.68, mane_x=50.0, tabard_x=54.0, drape_flare=11.0,
        )),
    ]
    run_keys: List[Tuple[float, List[float]]] = [(t, vec(d)) for t, d in run_half]
    for t, d in run_half:
        run_keys.append((t + 12.0, vec(_mirror_pose_dict(d))))

    return {
        "Walk_Agile": walk_keys,
        "Run_Ninja": run_keys,
    }


def map_pose_to_rig(
    rot_map: Dict[str, Quaternion],
    pos: Vector,
    rig_bone_names: set[str] | List[str] | Tuple[str, ...],
    rig_height: float = 10.0,
) -> Tuple[Dict[str, Quaternion], Vector, str]:
    """Adapta las rotaciones del sampler al rig destino (22h tipo Vetto o 17h tipo Fana)."""
    names = set(rig_bone_names)
    if "Pelvis" in names:
        mapped = {k: v for k, v in rot_map.items() if k in names}
        return mapped, pos.copy(), "Pelvis"

    remap = {
        "Pelvis": "Root",
        "Torso": "Spine",
        "Tabard": "Mantle",
    }
    mapped: Dict[str, Quaternion] = {}
    for k, v in rot_map.items():
        dst = remap.get(k, k)
        if dst in names:
            mapped[dst] = v
    scale = rig_height / 10.0
    return mapped, pos * scale, "Root"


def _build_guides(profile: ArchetypeProfile) -> Dict[str, List[Tuple[float, List[float], str]]]:
    rest = make_rest_pose(profile)
    p = lambda **kw: pose_from(rest, **kw)
    R = pose_from(rest)

    return {
        # 6. Dash_Burst (30f): compresión -> impulso raso -> frenado clavado
        "Dash_Burst": [
            (0, R, "smooth"),
            (5, p(
                lean=24, yaw=12, roll=-3, head_p=-16, head_y=-10,
                tl_x=-30, kl=52, fl_x=-14,
                tr_x=4, kr=46, fr_x=-36,
                dl=44, sl=-12, el=64, dr=44, sr=-18, er=62,
                slide=0.18, tabard_x=-20, mane_x=8, drape_flare=7,
            ), "in"),
            (9, p(
                lean=34, yaw=-6, roll=2, head_p=-24, head_y=4,
                tl_x=-38, kl=34, fl_x=18,
                tr_x=34, kr=28, fr_x=24,
                dl=58, sl=-42, el=32, dr=58, sr=-34, er=38,
                slide=-0.95, lift=0.36, tabard_x=18, mane_x=26, drape_flare=12,
            ), "out"),
            (15, p(
                lean=32, yaw=-4, roll=1, head_p=-22, head_y=3,
                tl_x=-34, kl=30, fl_x=14,
                tr_x=30, kr=32, fr_x=20,
                dl=56, sl=-38, el=28, dr=56, sr=-32, er=34,
                slide=-1.25, lift=0.18, tabard_x=20, mane_x=30, drape_flare=13,
            ), "linear"),
            (20, p(
                lean=22, yaw=14, roll=-4, head_p=-14, head_y=-12,
                tl_x=-28, kl=46, fl_x=-16,
                tr_x=18, kr=36, fr_x=-34,
                dl=42, sl=44, el=52, dr=50, sr=-16, er=58,
                slide=-0.55, lift=0.0, tabard_x=-14, mane_x=16, drape_flare=9,
            ), "out"),
            (25, p(
                lean=14, yaw=10, roll=-2, head_p=-9, head_y=-8,
                tl_x=-22, kl=30, fl_x=-8,
                tr_x=8, kr=24, fr_x=-26,
                dl=45, sl=38, el=49, dr=49, sr=-10, er=55,
                slide=-0.15, tabard_x=-10, mane_x=8, drape_flare=5,
            ), "smooth"),
            (30, R, "smooth"),
        ],

        # 7. Backstep_Evade (26f): compresión -> salto atrás en guardia -> aterrizaje bajo
        "Backstep_Evade": [
            (0, R, "smooth"),
            (4, p(
                lean=20, yaw=4, roll=0, head_p=-12, head_y=-4,
                tl_x=-26, kl=46, fl_x=-18,
                tr_x=-12, kr=42, fr_x=-28,
                dl=40, sl=42, el=64, dr=40, sr=26, er=62,
                slide=-0.10, tabard_x=-16, mane_x=6, drape_flare=6,
            ), "in"),
            (9, p(
                lean=-6, yaw=2, roll=2, head_p=2, head_y=-2,
                tl_x=-18, kl=32, fl_x=22,
                tr_x=18, kr=26, fr_x=24,
                dl=34, sl=54, el=78, dr=34, sr=46, er=76,
                slide=0.72, lift=0.44, tabard_x=-24, mane_x=-8, drape_flare=11,
            ), "out"),
            (15, p(
                lean=6, yaw=6, roll=-1, head_p=-4, head_y=-5,
                tl_x=-24, kl=38, fl_x=10,
                tr_x=12, kr=34, fr_x=-10,
                dl=38, sl=48, el=66, dr=38, sr=32, er=68,
                slide=0.88, lift=0.14, tabard_x=-18, mane_x=4, drape_flare=9,
            ), "in"),
            (19, p(
                lean=18, yaw=10, roll=-2, head_p=-10, head_y=-8,
                tl_x=-26, kl=44, fl_x=-16,
                tr_x=8, kr=42, fr_x=-34,
                dl=42, sl=38, el=58, dr=44, sr=4, er=60,
                slide=0.35, lift=0.0, tabard_x=-14, mane_x=10, drape_flare=6,
            ), "out"),
            (26, R, "smooth"),
        ],

        # 8. Turn_Left (18f): giro de combate 90° izquierda
        "Turn_Left": [
            (0, R, "smooth"),
            (5, p(
                pelvis_y=12, lean=14, yaw=28, roll=-3, head_p=-7, head_y=24,
                tl_x=-24, tl_y=10, tl_z=16, kl=38, fl_x=-14,
                tr_x=-4, tr_y=-6, tr_z=-12, kr=32, fr_x=-24,
                dl=46, sl=30, el=56, dr=46, sr=-6, er=58,
                sway=-0.10, mane_x=6, drape_flare=6,
            ), "smooth"),
            (10, p(
                pelvis_y=58, lean=16, yaw=76, roll=-4, head_p=-8, head_y=14,
                tl_x=-28, tl_y=8, tl_z=12, kl=40, fl_x=-12,
                tr_x=8, tr_y=-10, tr_z=-14, kr=28, fr_x=-28,
                dl=44, sl=38, el=52, dr=48, sr=-14, er=56,
                sway=0.08, lift=0.06, mane_x=10, drape_flare=8,
            ), "out"),
            (14, p(
                pelvis_y=86, lean=13, yaw=88, roll=-2, head_p=-7, head_y=-4,
                tl_x=-22, tl_y=6, tl_z=8, kl=28, fl_x=-8,
                tr_x=6, tr_y=-8, tr_z=-10, kr=24, fr_x=-26,
                dl=46, sl=35, el=49, dr=48, sr=-10, er=55,
                mane_x=5, drape_flare=4,
            ), "smooth"),
            (18, p(pelvis_y=80, yaw=90), "smooth"),
        ],

        # 9. Turn_Right (18f): giro de combate 90° derecha
        "Turn_Right": [
            (0, R, "smooth"),
            (5, p(
                pelvis_y=-28, lean=14, yaw=-24, roll=3, head_p=-7, head_y=-26,
                tl_x=-8, tl_y=6, tl_z=12, kl=34, fl_x=-20,
                tr_x=-22, tr_y=-10, tr_z=-18, kr=40, fr_x=-14,
                dl=48, sl=18, el=54, dr=44, sr=6, er=60,
                sway=0.10, mane_x=6, drape_flare=6,
            ), "smooth"),
            (10, p(
                pelvis_y=-74, lean=16, yaw=-78, roll=4, head_p=-8, head_y=-14,
                tl_x=6, tl_y=10, tl_z=14, kl=28, fl_x=-26,
                tr_x=-24, tr_y=-8, tr_z=-16, kr=38, fr_x=-14,
                dl=48, sl=10, el=56, dr=44, sr=20, er=52,
                sway=-0.08, lift=0.06, mane_x=10, drape_flare=8,
            ), "out"),
            (14, p(
                pelvis_y=-98, lean=13, yaw=-90, roll=2, head_p=-7, head_y=2,
                tl_x=-14, tl_y=6, tl_z=8, kl=26, fl_x=-10,
                tr_x=2, tr_y=-8, tr_z=-12, kr=24, fr_x=-24,
                dl=46, sl=30, el=50, dr=48, sr=-6, er=56,
                mane_x=5, drape_flare=4,
            ), "smooth"),
            (18, p(pelvis_y=-100, yaw=-90), "smooth"),
        ],

        # 10. Hit_PoiseFlinch (22f): recibe golpe con hiper-armadura, piernas plantadas
        "Hit_PoiseFlinch": [
            (0, R, "smooth"),
            (3, p(
                lean=-16, yaw=-14, roll=8, head_p=-24, head_y=-16, head_r=10,
                tl_x=-22, kl=32, fl_x=-10,
                tr_x=10, kr=28, fr_x=-30,
                dl=34, sl=-12, el=24, dr=32, sr=-26, er=22,
                slide=0.22, tabard_x=-14, mane_x=14, drape_flare=8,
            ), "out"),
            (7, p(
                lean=-10, yaw=-10, roll=6, head_p=-14, head_y=-12, head_r=7,
                tl_x=-20, kl=38, fl_x=-14,
                tr_x=8, kr=34, fr_x=-32,
                dl=38, sl=-18, el=30, dr=36, sr=-30, er=28,
                slide=0.16, tabard_x=-12, mane_x=18, drape_flare=6,
            ), "smooth"),
            (13, p(
                lean=16, yaw=12, roll=-3, head_p=-10, head_y=-8, head_r=0,
                tl_x=-19, kl=28, fl_x=-9,
                tr_x=6, kr=24, fr_x=-26,
                dl=45, sl=28, el=52, dr=48, sr=-2, er=58,
                slide=0.04, tabard_x=-10, mane_x=8, drape_flare=4,
            ), "smooth"),
            (22, R, "smooth"),
        ],

        # 11. Stagger_Knee (68f): caída pesada a rodilla derecha -> vulnerable -> recuperación
        "Stagger_Knee": [
            (0, R, "smooth"),
            (5, p(
                lean=-18, yaw=-16, roll=9, head_p=-22, head_y=-14, head_r=8,
                tl_x=-20, kl=34, fl_x=-12,
                tr_x=12, kr=36, fr_x=-30,
                dl=28, sl=-14, el=26, dr=26, sr=-24, er=24,
                slide=0.28, mane_x=14, drape_flare=9,
            ), "out"),
            (12, p(
                lean=14, yaw=10, roll=-5, head_p=8, head_y=4, head_r=-4,
                tl_x=-32, kl=52, fl_x=-16,
                tr_x=-6, kr=64, fr_x=-24,
                dl=54, sl=18, el=28, dr=56, sr=12, er=32,
                slide=0.40, tabard_x=-26, mane_x=4, drape_flare=8,
            ), "in"),
            (17, p(
                pelvis_y=-6, lean=28, yaw=6, roll=-3, head_p=18, head_y=4, head_r=-3,
                tl_x=-62, tl_y=6, kl=84, fl_x=-22,
                tr_x=10, tr_y=-6, kr=104, fr_x=22,
                dl=66, sl=28, el=18, dr=68, sr=12, er=16,
                slide=0.44, tabard_x=-36, mane_x=-4, drape_flare=12,
            ), "out"),
            (22, p(
                pelvis_y=-6, lean=32, yaw=6, roll=-2, head_p=20, head_y=3, head_r=-2,
                tl_x=-64, tl_y=6, kl=86, fl_x=-22,
                tr_x=12, tr_y=-6, kr=106, fr_x=24,
                dl=68, sl=24, el=22, dr=70, sr=8, er=18,
                slide=0.44, tabard_x=-38, mane_x=-6, drape_flare=12,
            ), "smooth"),
            # Dos respiraciones pesadas en ventana vulnerable (f22-f48)
            (31, p(
                pelvis_y=-6, lean=26, yaw=5, roll=-2, head_p=15, head_y=2, head_r=-2,
                tl_x=-64, tl_y=6, kl=86, fl_x=-22,
                tr_x=12, tr_y=-6, kr=106, fr_x=24,
                dl=66, sl=22, el=26, dr=68, sr=6, er=22,
                slide=0.44, tabard_x=-36, mane_x=-4, drape_flare=11,
            ), "smooth"),
            (39, p(
                pelvis_y=-6, lean=34, yaw=7, roll=-3, head_p=22, head_y=4, head_r=-3,
                tl_x=-64, tl_y=6, kl=86, fl_x=-22,
                tr_x=12, tr_y=-6, kr=106, fr_x=24,
                dl=69, sl=26, el=18, dr=71, sr=10, er=16,
                slide=0.44, tabard_x=-40, mane_x=-8, drape_flare=12,
            ), "smooth"),
            (48, p(
                pelvis_y=-6, lean=28, yaw=6, roll=-2, head_p=14, head_y=2, head_r=-2,
                tl_x=-62, tl_y=6, kl=84, fl_x=-22,
                tr_x=10, tr_y=-6, kr=104, fr_x=22,
                dl=64, sl=24, el=28, dr=66, sr=10, er=24,
                slide=0.42, tabard_x=-36, mane_x=-4, drape_flare=10,
            ), "in"),
            (56, p(
                pelvis_y=-8, lean=16, yaw=12, roll=-3, head_p=-12, head_y=-10,
                tl_x=-32, kl=46, fl_x=-14,
                tr_x=4, kr=42, fr_x=-28,
                dl=50, sl=24, el=52, dr=50, sr=-8, er=58,
                slide=0.14, tabard_x=-18, mane_x=12, drape_flare=7,
            ), "out"),
            (68, R, "smooth"),
        ],

        # 12. Roar_Enrage (54f): inhalación cerrada -> estallido/rugido -> vuelta a guardia
        "Roar_Enrage": [
            (0, R, "smooth"),
            (10, p(
                pelvis_y=0, lean=26, yaw=0, roll=0, head_p=14, head_y=0, head_r=0,
                tl_x=-26, tl_y=6, kl=48, fl_x=-20,
                tr_x=-20, tr_y=-6, kr=46, fr_x=-22,
                dl=44, sl=44, el=78, dr=44, sr=44, er=78,
                tabard_x=-22, mane_x=4, drape_flare=5,
            ), "smooth"),
            (14, p(
                pelvis_y=0, lean=30, yaw=0, roll=0, head_p=18, head_y=0, head_r=0,
                tl_x=-28, tl_y=6, kl=52, fl_x=-22,
                tr_x=-22, tr_y=-6, kr=50, fr_x=-24,
                dl=46, sl=48, el=84, dr=46, sr=48, er=84,
                tabard_x=-24, mane_x=6, drape_flare=4,
            ), "in"),
            (19, p(
                pelvis_y=0, lean=-18, yaw=0, roll=0, head_p=-32, head_y=0, head_r=0,
                tl_x=-20, tl_y=12, tl_z=10, kl=34, fl_x=-14,
                tr_x=-18, tr_y=-12, tr_z=-10, kr=32, fr_x=-14,
                dl=34, sl=-34, el=74, twl=16, dr=34, sr=-34, er=74, twr=-16,
                tabard_x=14, mane_x=34, drape_flare=18,
            ), "out"),
            (28, p(
                pelvis_y=0, lean=-16, yaw=2, roll=2, head_p=-30, head_y=0, head_r=0,
                tl_x=-21, tl_y=12, tl_z=10, kl=36, fl_x=-15,
                tr_x=-19, tr_y=-12, tr_z=-10, kr=34, fr_x=-15,
                dl=30, sl=-40, el=78, twl=18, dr=30, sr=-40, er=78, twr=-18,
                tabard_x=16, mane_x=40, drape_flare=20,
            ), "smooth"),
            (36, p(
                pelvis_y=0, lean=-10, yaw=-2, roll=-2, head_p=-22, head_y=0, head_r=0,
                tl_x=-20, tl_y=11, tl_z=9, kl=34, fl_x=-14,
                tr_x=-18, tr_y=-11, tr_z=-9, kr=32, fr_x=-14,
                dl=36, sl=-24, el=68, twl=10, dr=36, sr=-24, er=68, twr=-10,
                tabard_x=10, mane_x=28, drape_flare=14,
            ), "smooth"),
            (43, p(
                pelvis_y=-8, lean=16, yaw=6, roll=-2, head_p=-8, head_y=-5,
                tl_x=-20, kl=32, fl_x=-12,
                tr_x=4, kr=28, fr_x=-26,
                dl=44, sl=26, el=56, dr=46, sr=-6, er=60,
                tabard_x=-12, mane_x=10, drape_flare=6,
            ), "smooth"),
            (54, R, "smooth"),
        ],

        # 13. Death_Collapse (72f): tambaleo -> caída de rodillas -> desplome frontal pesado
        "Death_Collapse": [
            (0, R, "smooth"),
            (6, p(
                lean=-16, yaw=-18, roll=10, head_p=-20, head_y=-14,
                tl_x=-18, kl=30, fl_x=-12,
                tr_x=14, kr=32, fr_x=-30,
                dl=30, sl=-18, el=22, dr=28, sr=-22, er=18,
                slide=0.22, mane_x=12, drape_flare=8,
            ), "out"),
            (15, p(
                lean=18, yaw=8, roll=-6, head_p=12, head_y=4,
                tl_x=-34, kl=54, fl_x=-18,
                tr_x=-10, kr=64, fr_x=-16,
                dl=58, sl=10, el=24, dr=54, sr=6, er=28,
                slide=0.14, tabard_x=-26, mane_x=-4, drape_flare=9,
            ), "in"),
            (22, p(
                pelvis_x=0, pelvis_y=0, lean=26, yaw=4, roll=-2, head_p=22, head_y=2,
                tl_x=-58, tl_y=6, kl=98, fl_x=22,
                tr_x=-52, tr_y=-6, kr=96, fr_x=22,
                dl=66, sl=18, el=24, dr=66, sr=14, er=26,
                slide=0.05, tabard_x=-34, mane_x=-10, drape_flare=12,
            ), "out"),
            (31, p(
                pelvis_x=24, pelvis_y=0, lean=32, yaw=6, roll=-4, head_p=18, head_y=8,
                tl_x=-36, tl_y=6, kl=84, fl_x=28,
                tr_x=-32, tr_y=-6, kr=82, fr_x=26,
                dl=58, sl=44, el=18, dr=60, sr=36, er=22,
                slide=-0.85, tabard_x=-20, mane_x=-14, drape_flare=10,
            ), "in"),
            (46, p(
                pelvis_x=88, pelvis_y=0, lean=4, yaw=4, roll=2, head_p=-18, head_y=28, head_r=-10,
                tl_x=-12, tl_y=5, tl_z=6, kl=18, fl_x=16,
                tr_x=-6, tr_y=-7, tr_z=-10, kr=26, fr_x=18,
                dl=42, sl=64, el=38, dr=48, sr=26, er=28,
                slide=-3.25, tabard_x=4, mane_x=18, drape_flare=8,
            ), "in"),
            (51, p(
                pelvis_x=82, pelvis_y=0, lean=7, yaw=3, roll=3, head_p=-14, head_y=32, head_r=-12,
                tl_x=-15, tl_y=5, tl_z=6, kl=22, fl_x=18,
                tr_x=-8, tr_y=-7, tr_z=-10, kr=29, fr_x=20,
                dl=40, sl=68, el=42, dr=46, sr=30, er=32,
                slide=-3.38, tabard_x=6, mane_x=24, drape_flare=10,
            ), "out"),
            (60, p(
                pelvis_x=89, pelvis_y=0, lean=3, yaw=4, roll=2, head_p=-16, head_y=34, head_r=-12,
                tl_x=-10, tl_y=5, tl_z=8, kl=14, fl_x=18,
                tr_x=-4, tr_y=-8, tr_z=-12, kr=22, fr_x=22,
                dl=38, sl=66, el=44, dr=44, sr=28, er=30,
                slide=-3.42, tabard_x=4, mane_x=16, drape_flare=7,
            ), "smooth"),
            (72, p(
                pelvis_x=89, pelvis_y=0, lean=3, yaw=4, roll=2, head_p=-16, head_y=34, head_r=-12,
                tl_x=-10, tl_y=5, tl_z=8, kl=14, fl_x=18,
                tr_x=-4, tr_y=-8, tr_z=-12, kr=22, fr_x=22,
                dl=38, sl=66, el=44, dr=44, sr=28, er=30,
                slide=-3.42, tabard_x=4, mane_x=16, drape_flare=7,
            ), "smooth"),
        ],
    }


def _evaluate_arm(side: float, drop: float, swing: float, elbow: float, twist: float, flare: float) -> Tuple[Quaternion, Quaternion, Quaternion]:
    """Calcula UpperArm, Forearm y Hand desde el T-pose del rig de Vetto."""
    # side=+1 (.L, +X), side=-1 (.R, -X)
    arm_dir = X(-swing) @ Y(side * drop) @ Z(side * flare)
    axis = Vector((side, 0.0, 0.0))
    swing_q = axis.rotation_difference(arm_dir @ axis)
    upper = swing_q
    forearm = swing_q.inverted() @ arm_dir @ X(side * twist) @ Z(-side * elbow)
    hand = Z(-side * min(10.0, elbow * 0.14))
    return upper, forearm, hand


def _pose_dict_to_rot(d: Dict[str, float], lag: float = 0.0) -> Tuple[Dict[str, Quaternion], Vector]:
    """Convierte el diccionario de ángulos a rotaciones de mundo por hueso + offset Pelvis."""
    pelvis_q = Z(d["pelvis_y"]) @ Y(d["pelvis_z"]) @ X(d["pelvis_x"])
    torso_q = Z(d["yaw"]) @ Y(d["roll"]) @ X(d["lean"])
    head_q = Z(d["head_y"]) @ Y(d["head_r"]) @ X(d["head_p"])

    rot: Dict[str, Quaternion] = {
        "Root": Quaternion(),
        "Pelvis": pelvis_q,
        "Torso": torso_q,
        "Head": head_q,
        "Mane": X(-d["lean"] * 0.42 + d["mane_x"] + lag) @ Z(-d["yaw"] * 0.30),
        "Tabard": X(d["tabard_x"] + lag * 0.35),
    }

    # Piernas independientes
    rot["Thigh.L"] = Z(d["tl_z"]) @ Y(d["tl_y"]) @ X(d["tl_x"])
    rot["Shin.L"] = X(d["kl"])
    rot["Foot.L"] = Y(d["fl_z"]) @ X(d["fl_x"])

    rot["Thigh.R"] = Z(d["tr_z"]) @ Y(d["tr_y"]) @ X(d["tr_x"])
    rot["Shin.R"] = X(d["kr"])
    rot["Foot.R"] = Y(d["fr_z"]) @ X(d["fr_x"])

    # Brazos independientes
    u_l, f_l, h_l = _evaluate_arm(1.0, d["dl"], d["sl"], d["el"], d["twl"], d["fll"])
    u_r, f_r, h_r = _evaluate_arm(-1.0, d["dr"], d["sr"], d["er"], d["twr"], d["flr"])
    rot["UpperArm.L"], rot["Forearm.L"], rot["Hand.L"] = u_l, f_l, h_l
    rot["UpperArm.R"], rot["Forearm.R"], rot["Hand.R"] = u_r, f_r, h_r

    # Secundarios por lado
    flare = d["drape_flare"]
    rot["Drape.L"] = X(0.50 * d["tl_x"]) @ Y(-flare - abs(lag) * 0.25)
    rot["Drape.R"] = X(0.50 * d["tr_x"]) @ Y(flare + abs(lag) * 0.25)
    rot["Mane.L"] = X(lag * 0.55) @ Y(-(2.0 + abs(lag) * 0.30))
    rot["Mane.R"] = X(lag * 0.55) @ Y(2.0 + abs(lag) * 0.30)

    pos = Vector((d["sway"], d["slide"], d["lift"]))
    return rot, pos


def build_sampler(profile_name: str = "beast_brawler") -> Callable[[str, float], Tuple[Dict[str, Quaternion], Vector]]:
    """Devuelve una función sampler(clip_name, frame) parametrizada por perfil."""
    profile = ARCHETYPE_PROFILES[profile_name]
    rest = make_rest_pose(profile)
    guides = _build_guides(profile)
    female_cycles = _build_female_cycles(profile)
    agile_male_cycles = _build_agile_male_cycles(profile)
    agg = profile.aggression

    def sample(name: str, f: float) -> Tuple[Dict[str, Quaternion], Vector]:
        spec = CLIP_MAP[name]
        phase = 2.0 * pi * (f / spec.frames)
        s = sin(phase)
        c = cos(phase)
        d = dict(rest)
        lag = 0.0

        if name == "Idle_Combat":
            breath = sin(phase)
            pulse = sin(phase * 2.0)
            d["lean"] += 2.6 * breath
            d["yaw"] += 3.2 * c
            d["roll"] += 1.6 * s
            d["head_p"] += -2.8 * breath
            d["head_y"] += -2.4 * c
            d["kl"] += 4.5 * breath
            d["kr"] += 4.5 * breath
            d["tl_x"] += -2.2 * breath
            d["tr_x"] += -2.2 * breath
            d["fl_x"] += -2.3 * breath
            d["fr_x"] += -2.3 * breath
            d["dl"] += 2.5 * breath
            d["dr"] += 2.5 * breath
            d["sl"] += 4.0 * breath + 1.2 * pulse
            d["sr"] += 3.0 * breath
            d["el"] += 6.0 * c
            d["er"] += -4.5 * c
            d["sway"] = 0.075 * c
            d["mane_x"] = 2.0 + 3.2 * sin(phase - 0.6)
            d["tabard_x"] = -8.0 - 2.0 * breath
            d["drape_flare"] = 3.0 + 1.5 * abs(s)
            lag = 2.2 * sin(phase - 0.5)

        elif name == "Walk_Stalk":
            stride = 22.0 * agg
            lift_k = 34.0
            d["pelvis_y"] = 5.0 * c
            d["lean"] = 13.0 + profile.lean_bias + 2.4 * sin(2.0 * phase)
            d["yaw"] = 9.0 * c
            d["roll"] = 3.8 * s
            d["head_p"] = -7.0 - 1.5 * sin(2.0 * phase)
            d["head_y"] = -7.0 * c
            d["head_r"] = -2.5 * s
            for side, tag in ((1.0, "l"), (-1.0, "r")):
                step = side * c
                flight = max(0.0, -side * s)
                knee = 15.0 + profile.crouch_bias + (flight ** 1.5) * lift_k
                thigh = -stride * step - 0.48 * knee
                toe = flight * 16.0
                d[f"t{tag}_x"] = thigh
                d[f"t{tag}_y"] = side * 3.5
                d[f"t{tag}_z"] = 0.0
                d[f"k{tag}"] = knee
                d[f"f{tag}_x"] = -thigh - knee + toe
                d[f"d{tag}"] = 50.0 - profile.arm_spread
                d[f"s{tag}"] = -26.0 * step + 6.0
                d[f"e{tag}"] = 34.0 - 10.0 * step
            d["sway"] = 0.16 * s
            d["mane_x"] = 6.0 + 3.0 * sin(2.0 * phase - 0.5)
            d["tabard_x"] = -14.0
            d["drape_flare"] = 4.5 + 2.0 * abs(c)
            lag = 3.0 * sin(2.0 * phase - 0.7)

        elif name == "Run_Predator":
            stride = 38.0 * agg
            d["pelvis_y"] = 7.0 * c
            d["lean"] = 24.0 + profile.lean_bias + 2.8 * sin(2.0 * phase)
            d["yaw"] = 14.0 * c
            d["roll"] = 4.5 * s
            d["head_p"] = -16.0 - 2.0 * sin(2.0 * phase)
            d["head_y"] = -10.0 * c
            d["head_r"] = -3.0 * s
            for side, tag in ((1.0, "l"), (-1.0, "r")):
                step = side * c
                flight = max(0.0, -side * s)
                knee = 22.0 + profile.crouch_bias + (flight ** 1.45) * 58.0
                thigh = -stride * step - 0.50 * knee
                toe = flight * 26.0
                d[f"t{tag}_x"] = thigh
                d[f"t{tag}_y"] = side * 4.5
                d[f"t{tag}_z"] = 0.0
                d[f"k{tag}"] = knee
                d[f"f{tag}_x"] = -thigh - knee + toe
                d[f"d{tag}"] = 48.0 - profile.arm_spread
                d[f"s{tag}"] = -48.0 * step - 6.0
                d[f"e{tag}"] = 58.0 - 16.0 * step
            d["sway"] = 0.11 * s
            d["lift"] = 0.22 * (max(0.0, -cos(2.0 * phase + 0.5)) ** 2)
            d["mane_x"] = 20.0 + 5.0 * sin(2.0 * phase - 0.4)
            d["tabard_x"] = -12.0 + 10.0 * sin(2.0 * phase)
            d["drape_flare"] = 8.0 + 3.0 * abs(c)
            lag = 5.5 * sin(2.0 * phase - 0.6)

        elif name in ("Strafe_Left", "Strafe_Right"):
            direction = 1.0 if name == "Strafe_Left" else -1.0
            d["pelvis_y"] = -8.0 * direction
            d["pelvis_z"] = 4.0 * direction * s
            d["lean"] = 14.0 + profile.lean_bias + 1.5 * sin(2.0 * phase)
            d["yaw"] = 10.0 * direction
            d["roll"] = -5.0 * direction
            d["head_p"] = -9.0
            d["head_y"] = -8.0 * direction
            d["head_r"] = 4.0 * direction
            for side, tag in ((1.0, "l"), (-1.0, "r")):
                open_phase = max(0.0, side * direction * s)
                cross_phase = max(0.0, -side * direction * s)
                knee = 24.0 + profile.crouch_bias + 22.0 * open_phase + 12.0 * cross_phase
                abd = side * (12.0 + 18.0 * open_phase - 4.0 * cross_phase)
                d[f"t{tag}_x"] = -12.0 - 0.5 * knee
                d[f"t{tag}_y"] = abd
                d[f"t{tag}_z"] = -side * 3.0 * direction
                d[f"k{tag}"] = knee
                d[f"f{tag}_x"] = -d[f"t{tag}_x"] - knee + 12.0 * open_phase
                d[f"f{tag}_z"] = -abd * 0.55
            # Brazos en guardia apuntando al objetivo frontal
            d["dl"] = 42.0 - profile.arm_spread
            d["sl"] = 36.0 + 4.0 * direction * c
            d["el"] = 58.0
            d["dr"] = 44.0 - profile.arm_spread
            d["sr"] = 12.0 - 4.0 * direction * c
            d["er"] = 60.0
            d["sway"] = 0.20 * direction * s
            d["mane_x"] = 6.0 + 3.0 * abs(s)
            d["tabard_x"] = -14.0
            d["drape_flare"] = 6.0 + 3.0 * abs(s)
            lag = 3.0 * sin(2.0 * phase - 0.5)

        elif name in ("Walk_Female", "Run_Female"):
            ks = female_cycles[name]
            d = sample_periodic_keys(ks, f, float(spec.frames))
            d["lift"] = max(0.0, d["lift"])
            prev = sample_periodic_keys(ks, f - 2.0, float(spec.frames))
            lag = (prev["lean"] - d["lean"]) * 0.40

        elif name in ("Walk_Agile", "Run_Ninja"):
            ks = agile_male_cycles[name]
            d = sample_periodic_keys(ks, f, float(spec.frames))
            d["lift"] = max(0.0, d["lift"])
            prev = sample_periodic_keys(ks, f - 2.0, float(spec.frames))
            lag = (prev["lean"] - d["lean"]) * 0.35

        else:
            ks = guides[name]
            d = sample_keys(ks, f)
            prev = sample_keys(ks, max(0.0, f - 4.0))
            lag = (prev["lean"] - d["lean"]) * 0.34

        return _pose_dict_to_rot(d, lag=lag)

    return sample
