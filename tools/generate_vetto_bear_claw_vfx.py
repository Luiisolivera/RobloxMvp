"""Genera los 2 flipbooks 1024x1024 (4x4) para el nuevo ataque Garra de Oso de Vetto.

Usa vfxtex.py (skill roblox-vfx) con el Python de Blender (incluye numpy 2.3):
    "C:\\Program Files\\Blender Foundation\\Blender 5.3\\5.3\\python\\bin\\python.exe" tools/generate_vetto_bear_claw_vfx.py

Salidas en art/Personajes/Vetto/Ataques/VFXTextures/bear_claw_out/:
1. VettoBearFlame.flipbook.png  — Llamaradas orgánicas asimétricas en bucle (para aura marrón y estallido).
2. VettoBearClaw3.flipbook.png  — Tres marcas de garra paralelas curvas que aparecen, se alargan y se rompen en chispas.
"""
from __future__ import annotations

import os
import sys
from pathlib import Path

import numpy as np

SKILL_SCRIPTS = r"C:\Users\Usuario 1\.gemini\config\plugins\migrated-settings\skills\roblox-vfx\scripts"
if SKILL_SCRIPTS not in sys.path:
    sys.path.insert(0, SKILL_SCRIPTS)

import vfxtex as vt  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
OUT_DIR = ROOT / "art" / "Personajes" / "Vetto" / "Ataques" / "VFXTextures" / "bear_claw_out"
vt.OUTPUT_DIR = str(OUT_DIR)

# Ruidos precalculados que se envuelven por cuadro para movimiento orgánico
NOISE_A = vt.tex_noise(256, scale=4, octaves=4, seed=17)
NOISE_B = vt.tex_noise(256, scale=7, octaves=3, seed=41)
NOISE_BREAK = vt.tex_noise(256, scale=6, octaves=4, seed=83)
NOISE_SPARK = vt.tex_noise(256, scale=14, octaves=2, seed=129)

# Tres marcas de garra paralelas con fuerte arco convexo (fieles a los cuadros 5-7 de la lámina)
CLAW_CURVES = [
    # (puntos, grosor base, sesgo de longitud)
    (
        vt.tex_curve([(-0.68, -0.60), (-0.18, -0.34), (0.20, 0.04), (0.46, 0.44), (0.60, 0.80)], samples=32),
        0.185,
        0.92,
    ),
    (
        vt.tex_curve([(-0.56, -0.74), (0.00, -0.44), (0.38, -0.02), (0.62, 0.42), (0.72, 0.78)], samples=32),
        0.245,
        1.00,
    ),
    (
        vt.tex_curve([(-0.34, -0.80), (0.20, -0.50), (0.56, -0.10), (0.76, 0.30), (0.82, 0.64)], samples=32),
        0.175,
        0.88,
    ),
]


def _flame_tongue(x: np.ndarray, y: np.ndarray, cx: float, bottom: float, height: float, width: float, tilt: float, phase: float, seed: int) -> np.ndarray:
    """Genera el campo con signo de una lengua de fuego ascendente, curva y afilada."""
    t_h = np.clip((y - bottom) / max(1e-4, height), 0.0, 1.0)
    # Desplazamiento sinuoso con el tiempo (bucle perfecto en phase en 0..2pi)
    sway = (
        tilt * (t_h ** 1.2)
        + 0.09 * np.sin(t_h * 4.2 - phase + seed * 1.1) * (0.25 + 0.75 * t_h)
        + 0.04 * np.cos(t_h * 7.5 - phase * 2.0 + seed * 2.3) * t_h
    )
    dx = x - (cx + sway)
    # Silueta ancha abajo y punta fina arriba
    profile = width * np.sin(np.clip(t_h * 0.92 + 0.06, 0.0, 1.0) * np.pi) ** 0.72 * (1.0 - 0.58 * t_h)
    inside_y = (y >= bottom - 0.05) & (y <= bottom + height + 0.05)
    # Restar ligeramente en extremos para puntas afiladas
    end_fade = np.minimum((y - bottom + 0.02) * 3.5, (bottom + height - y + 0.02) * 3.5)
    field = np.minimum(profile - np.abs(dx), end_fade * 0.4)
    return np.where(inside_y, field, -1.0)


def bear_flame(t: float, size: int):
    """Llama bestial asimétrica en bucle (4x4): dos tonos duros con muescas y núcleo vivo."""
    x, y = vt.tex_coords(size)
    phase = t * 2.0 * np.pi
    # Desplazamiento de ruido circular para que el loop sea continuo entre t=0 y t=1
    u_off = 0.14 * np.cos(phase)
    v_off = -t * 1.0
    n_warp = vt.tex_sample(NOISE_A, x * 0.42 + u_off + 0.3, y * 0.42 + v_off)
    n_detail = vt.tex_sample(NOISE_B, x * 0.55 - u_off * 0.7, y * 0.65 + v_off * 1.0 + 0.25)

    wx = x + (n_warp - 0.5) * 0.20
    wy = y + (n_detail - 0.5) * 0.12

    # 3 lenguas desiguales superpuestas para una silueta anime orgánica y no simétrica
    t1 = _flame_tongue(wx, wy, cx=-0.02, bottom=-0.78, height=1.42, width=0.44, tilt=0.06, phase=phase, seed=1)
    t2 = _flame_tongue(wx, wy, cx=-0.24, bottom=-0.72, height=1.06, width=0.28, tilt=-0.16, phase=phase, seed=3)
    t3 = _flame_tongue(wx, wy, cx=0.22, bottom=-0.70, height=1.18, width=0.30, tilt=0.18, phase=phase, seed=5)
    body = np.maximum.reduce([t1, t2, t3])

    # Núcleo interior más brillante (dos tonos limpios)
    core_t1 = _flame_tongue(wx, wy, cx=-0.01, bottom=-0.72, height=0.96, width=0.25, tilt=0.04, phase=phase, seed=2)
    core_t2 = _flame_tongue(wx, wy, cx=0.12, bottom=-0.66, height=0.72, width=0.15, tilt=0.10, phase=phase, seed=6)
    core = np.maximum(core_t1, core_t2)

    # Mordidas de espacio negativo para sensación de flama desgarrada
    notch = vt.tex_sample(NOISE_B, x * 0.6 + 0.15, y * 0.7 + v_off * 1.0)
    cut = np.clip((y + 0.35) / 1.1, 0.0, 1.0) * 0.18
    body_cut = body - np.maximum(0.0, notch - 0.52) * (0.28 + cut)

    # Margen de seguridad dentro de la celda (evita que toque el borde del cuadro)
    pad_mask = np.clip(0.88 - np.maximum(np.abs(x), np.abs(y)), -1.0, 1.0)
    body_cut = np.minimum(body_cut, pad_mask)

    alpha = vt.tex_edge(body_cut, at=0.01, soft=0.010)
    inner = vt.tex_edge(core, at=0.01, soft=0.012)
    # Dos tonos: cuerpo 0.66 (marrón/ámbar), núcleo 1.0 (dorado)
    value = 0.64 + 0.36 * inner
    return alpha, value


def bear_claw3(t: float, size: int):
    """Tres marcas de garra paralelas curvas (4x4 OneShot):
    - t=0.00..0.25: aparecen rápido barriendo de abajo-izq a arriba-der
    - t=0.27..0.55: se alargan y brillan con bordes de energía afilados
    - t=0.60..0.93: se estrechan desde la cola y se rompen en chispas
    - t=1.00: celda limpia para disolución sin cortes bruscos
    """
    if t >= 0.96:
        return np.zeros((size, size), dtype=np.float32)

    x, y = vt.tex_coords(size)
    wx, wy = vt.tex_warp(x, y, amount=0.032, scale=4.0, seed=19, t=t * 0.25)

    # Extensión a lo largo del arco: barre rápido y luego se consume desde atrás
    draw_end = float(np.clip(0.24 + 0.80 * vt.tex_ease(t * 3.6, power=2.6), 0.0, 1.0))
    draw_start = float(np.clip((t - 0.42) * 1.65, 0.0, 0.96))

    # Elongación sutil en los cuadros 6-8 (estiramiento cinematográfico)
    stretch = 1.0 + 0.08 * float(np.clip((t - 0.20) * 1.4, 0.0, 1.0))
    sx = wx / stretch
    sy = wy / stretch

    # Grosor: pico al principio del impacto, se adelgaza al disiparse
    thin_factor = float(1.0 - 0.58 * np.clip((t - 0.32) / 0.68, 0.0, 1.0))
    if t < 0.14:
        thin_factor *= 0.82 + 0.18 * (t / 0.14)

    field = np.full_like(x, -1.0)
    core_field = np.full_like(x, -1.0)

    for idx, (path, base_w, len_bias) in enumerate(CLAW_CURVES):
        local_end = float(np.clip(draw_end * len_bias + (0.04 if idx == 1 else 0.0), 0.05, 1.0))
        local_start = float(np.clip(draw_start + (0.03 if idx != 1 else 0.0), 0.0, max(0.0, local_end - 0.02)))

        # Perfil afilado en ambos extremos y grueso cerca del tercio frontal
        def w_fn(u, bw=base_w, tf=thin_factor):
            head_taper = np.sin(np.clip(u * 3.8, 0.0, 1.0) * np.pi / 2.0)
            tail_taper = (1.0 - np.clip(u, 0.0, 1.0)) ** 0.72
            return bw * tf * (0.14 + 0.86 * head_taper * tail_taper)

        def w_core(u, bw=base_w * 0.44, tf=thin_factor):
            head_taper = np.sin(np.clip(u * 4.0, 0.0, 1.0) * np.pi / 2.0)
            tail_taper = (1.0 - np.clip(u, 0.0, 1.0)) ** 0.78
            return bw * tf * (0.08 + 0.92 * head_taper * tail_taper)

        stroke = vt.tex_stroke(sx, sy, path, w_fn, start=local_start, end=local_end)
        cstroke = vt.tex_stroke(sx, sy, path, w_core, start=local_start, end=local_end)
        field = np.maximum(field, stroke)
        core_field = np.maximum(core_field, cstroke)

    # Desgaste/fractura en esquirlas alargadas a partir de t > 0.45
    n_brk = vt.tex_sample(NOISE_BREAK, x * 0.65 + 0.25 - t * 0.28, y * 0.65 - t * 0.28)
    n_spk = vt.tex_sample(NOISE_SPARK, x * 0.85 - t * 0.38, y * 0.85 - t * 0.38)
    break_amt = float(np.clip((t - 0.46) / 0.50, 0.0, 1.0))
    erode_mask = (n_brk + 0.30 * n_spk) - break_amt * 1.15

    # Pequeñas esquirlas direccionales (trazos afilados saliendo en la dirección del zarpazo)
    shards = np.full_like(x, -1.0)
    if t >= 0.22:
        st = (t - 0.22) / 0.78
        rng_s = np.random.default_rng(33)
        for _ in range(10):
            ang = rng_s.uniform(0.65, 1.35)
            r0 = rng_s.uniform(0.05, 0.65)
            ox = rng_s.uniform(-0.45, 0.55) + np.cos(ang) * st * 0.22
            oy = rng_s.uniform(-0.55, 0.50) + np.sin(ang) * st * 0.22
            ln = rng_s.uniform(0.10, 0.22) * (1.0 - 0.65 * st)
            w_s = rng_s.uniform(0.018, 0.036) * (1.0 - 0.70 * st)
            p_a = (ox - np.cos(ang) * ln * 0.5, oy - np.sin(ang) * ln * 0.5)
            p_b = (ox + np.cos(ang) * ln * 0.5, oy + np.sin(ang) * ln * 0.5)
            spath = vt.tex_curve([p_a, p_b], samples=6)
            shards = np.maximum(shards, vt.tex_stroke(x, y, spath, [0.0, w_s, 0.0]))
        shards = np.where((field > -0.22) | (break_amt > 0.25), shards, -1.0)

    # Margen de seguridad de celda (evita sangrado)
    pad_mask = np.clip(0.89 - np.maximum(np.abs(x), np.abs(y)), -1.0, 1.0)

    body_alpha = vt.tex_edge(np.minimum(field, pad_mask), at=0.0, soft=0.009)
    if break_amt > 0.0:
        body_alpha = body_alpha * vt.tex_edge(erode_mask, at=0.02, soft=0.022)

    shard_alpha = vt.tex_edge(np.minimum(shards, pad_mask), at=0.002, soft=0.008)
    alpha = np.clip(np.maximum(body_alpha, shard_alpha * 0.92), 0.0, 1.0)

    core_alpha = vt.tex_edge(np.minimum(core_field, pad_mask), at=0.0, soft=0.010)
    # Dos tonos marcados: borde marrón/ámbar (0.58) y núcleo central dorado-blanco (1.0)
    value = 0.58 + 0.42 * core_alpha
    return alpha, value


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    p1 = vt.draw_flipbook("VettoBearFlame", bear_flame, grid=4, loop=True, fps=24, mode="alpha", padding=6)
    p2 = vt.draw_flipbook("VettoBearClaw3", bear_claw3, grid=4, loop=False, fps=30, mode="alpha", padding=6)
    print(f"OK generado: {p1}")
    print(f"OK generado: {p2}")


if __name__ == "__main__":
    main()
