"""Genera las 6 texturas VFX RGBA (512x512) para los 3 ataques de Vetto.

Ejecutar con el Python de Blender (incluye numpy):
    "C:\\Program Files\\Blender Foundation\\Blender 5.3\\5.3\\python\\bin\\python.exe" tools/generate_vetto_vfx_textures.py

Texturas (luminancia blanca + alpha limpio para que ColorSequence tiña fielmente):
1. vetto_beast_aura.png    — Lenguas de aura bestial (brillo/sombra por twin).
2. vetto_claw_slash.png    — Zarpazo diagonal triple con puntas afiladas.
3. vetto_curse_sigil.png   — Sello oscuro espinoso de Maldición al Contacto.
4. vetto_rune_circle.png   — Círculo de runas demoníacas de doble anillo (Bestia Mítica).
5. vetto_soft_smoke.png    — Humo orgánico suave para polvo/impacto (LightInfluence = 1).
6. vetto_energy_spark.png  — Destello/chispa direccional afilada.
"""
from __future__ import annotations

import math
import struct
import zlib
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
OUT_DIR = ROOT / "art" / "Personajes" / "Vetto" / "Ataques" / "VFXTextures"
SIZE = 512


def write_png_rgba(path: Path, rgba: np.ndarray) -> None:
    """Guarda un array float32 (H, W, 4) en [0, 1] como PNG RGBA 8-bit."""
    arr = np.clip(rgba * 255.0 + 0.5, 0, 255).astype(np.uint8)
    h, w, _ = arr.shape
    raw = b"".join(b"\x00" + arr[y].tobytes() for y in range(h))

    def chunk(tag: bytes, data: bytes) -> bytes:
        crc = zlib.crc32(tag + data) & 0xFFFFFFFF
        return struct.pack("!I", len(data)) + tag + data + struct.pack("!I", crc)

    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack("!IIBBBBB", w, h, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, level=6))
    png += chunk(b"IEND", b"")
    path.write_bytes(png)


def grid(size: int = SIZE):
    lin = np.linspace(-1.0, 1.0, size, dtype=np.float32)
    x, y = np.meshgrid(lin, lin)
    r = np.sqrt(x * x + y * y)
    ang = np.arctan2(y, x)
    return x, y, r, ang


def smooth_noise(h: int, w: int, freq: int, seed: int = 0) -> np.ndarray:
    rng = np.random.default_rng(seed)
    coarse = rng.random((freq + 1, freq + 1), dtype=np.float32)
    yy = np.linspace(0, freq, h, endpoint=False, dtype=np.float32)
    xx = np.linspace(0, freq, w, endpoint=False, dtype=np.float32)
    yi = yy.astype(np.int32)
    xi = xx.astype(np.int32)
    yf = yy - yi
    xf = xx - xi
    # Smoothstep
    yf = yf * yf * (3.0 - 2.0 * yf)
    xf = xf * xf * (3.0 - 2.0 * xf)
    c00 = coarse[yi[:, None], xi[None, :]]
    c10 = coarse[yi[:, None], xi[None, :] + 1]
    c01 = coarse[yi[:, None] + 1, xi[None, :]]
    c11 = coarse[yi[:, None] + 1, xi[None, :] + 1]
    top = c00 + (c10 - c00) * xf[None, :]
    bot = c01 + (c11 - c01) * xf[None, :]
    return top + (bot - top) * yf[:, None]


def fbm(octaves=(4, 8, 16, 32), weights=(0.5, 0.25, 0.15, 0.10), seed: int = 1) -> np.ndarray:
    acc = np.zeros((SIZE, SIZE), dtype=np.float32)
    for i, (f, wt) in enumerate(zip(octaves, weights)):
        acc += smooth_noise(SIZE, SIZE, f, seed + i * 31) * wt
    return acc / sum(weights)


def pack_white(alpha: np.ndarray, rgb_boost: np.ndarray | None = None) -> np.ndarray:
    a = np.clip(alpha, 0.0, 1.0)
    lum = np.ones_like(a) if rgb_boost is None else np.clip(rgb_boost, 0.0, 1.0)
    rgba = np.stack([lum, lum, lum, a], axis=-1)
    return rgba


def make_beast_aura() -> np.ndarray:
    x, y, r, _ = grid()
    n1 = fbm((4, 8, 16, 32), seed=11)
    n2 = fbm((6, 12, 24), seed=42)
    # Flama vertical alargada con borde feroz
    yn = (1.0 - y) * 0.5  # 0 abajo, 1 arriba
    width = np.maximum(0.08, 0.52 * np.maximum(0.0, np.sin(np.clip(yn, 0.0, 1.0) * math.pi)) ** 0.72 * (1.0 - 0.38 * yn))
    warp = (n1 - 0.5) * 0.34 * (0.35 + yn)
    dist_x = np.abs(x + warp) / width
    body = np.clip(1.0 - dist_x, 0.0, 1.0) ** 1.35
    licks = np.clip((n2 - 0.26) * 2.2, 0.0, 1.0)
    vert_fade = np.clip(yn * 4.5, 0.0, 1.0) * np.clip((1.0 - yn) * 2.6, 0.0, 1.0)
    alpha = body * (0.45 + 0.75 * licks) * vert_fade
    alpha = np.clip((alpha - 0.06) * 1.45, 0.0, 1.0)
    core = np.clip(alpha ** 0.65, 0.0, 1.0)
    return pack_white(alpha, 0.75 + 0.25 * core)


def make_claw_slash() -> np.ndarray:
    x, y, _, _ = grid()
    # Rotar 30 grados para un zarpazo diagonal agresivo
    ca, sa = math.cos(math.radians(-28)), math.sin(math.radians(-28))
    u = x * ca - y * sa
    v = x * sa + y * ca
    n = fbm((8, 16, 32), seed=77)
    alpha = np.zeros_like(x)
    # 3 garras arqueadas paralelas
    for offset, thick, length, curve in ((-0.26, 0.065, 0.88, 0.14), (0.0, 0.092, 0.96, 0.11), (0.26, 0.062, 0.86, 0.15)):
        arc_v = offset + curve * (u * u) - 0.05 * u
        taper = np.clip(1.0 - (np.abs(u) / length) ** 1.8, 0.0, 1.0)
        # Más ancho en la zona de ataque (-0.2), muy afilado en los extremos
        bias = np.clip(1.0 - ((u + 0.12) / length) ** 2, 0.0, 1.0) ** 0.8
        w_here = thick * np.maximum(0.015, bias)
        d = np.abs(v - arc_v + (n - 0.5) * 0.025) / w_here
        stripe = np.clip(1.0 - d, 0.0, 1.0) ** 1.6 * taper
        alpha = np.maximum(alpha, stripe)
    alpha = np.clip(alpha * 1.25, 0.0, 1.0)
    core = np.clip(alpha ** 0.45, 0.0, 1.0)
    return pack_white(alpha, 0.82 + 0.18 * core)


def make_curse_sigil() -> np.ndarray:
    x, y, r, ang = grid()
    n = fbm((8, 16, 32), seed=99)
    # Anillo exterior dentado con espinas de maldición
    outer_r = 0.72 + 0.07 * np.cos(ang * 8.0) + 0.04 * (n - 0.5)
    ring1 = np.exp(-((r - outer_r) / 0.036) ** 2)
    # Segundo anillo fino roto
    ring2 = np.exp(-((r - 0.52) / 0.022) ** 2) * np.clip(np.sin(ang * 6.0) + 0.65, 0.0, 1.0)
    # Espinas radiales hacia fuera
    spikes = np.clip(np.cos(ang * 8.0) ** 10, 0.0, 1.0)
    spike_mask = np.clip(1.0 - np.abs(r - 0.80) / 0.18, 0.0, 1.0)
    spike_layer = spikes * spike_mask
    # Estrella maldita interior de 6 puntas
    star_r = 0.34 + 0.15 * np.abs(np.cos(ang * 3.0))
    star = np.exp(-((r - star_r) / 0.026) ** 2)
    # Ojo central amenazante
    eye = np.exp(-((x / 0.20) ** 2 + (y / 0.08) ** 2) ** 1.6)
    alpha = np.clip(np.maximum.reduce([ring1, ring2 * 0.85, spike_layer * 0.9, star * 0.95, eye]), 0.0, 1.0)
    alpha *= np.clip((0.98 - r) * 8.0, 0.0, 1.0)
    return pack_white(alpha)


def make_rune_circle() -> np.ndarray:
    x, y, r, ang = grid()
    # Dos anillos principales nítidos
    r_outer = np.exp(-((r - 0.86) / 0.022) ** 2)
    r_mid = np.exp(-((r - 0.71) / 0.016) ** 2)
    r_inner = np.exp(-((r - 0.44) / 0.018) ** 2)
    # Bandas de runas entre r=0.73 y r=0.84 (16 glifos geométricos)
    band = ((r > 0.735) & (r < 0.835)).astype(np.float32)
    cell = (ang + math.pi) / (2.0 * math.pi) * 16.0
    local_a = np.mod(cell, 1.0) - 0.5
    glyph_id = np.floor(cell) % 4.0
    # Glifos distintos según índice (líneas verticales, diagonales, cruces)
    g0 = np.exp(-((local_a) / 0.10) ** 2)
    g1 = np.exp(-(((local_a) - (r - 0.785) * 4.0) / 0.09) ** 2)
    g2 = np.exp(-(((local_a) + (r - 0.785) * 4.0) / 0.09) ** 2)
    g3 = np.maximum(np.exp(-((local_a - 0.16) / 0.08) ** 2), np.exp(-((local_a + 0.16) / 0.08) ** 2))
    glyph = np.where(glyph_id == 0, g0, np.where(glyph_id == 1, g1, np.where(glyph_id == 2, g2, g3))) * band
    # Polígono/estrella de 8 puntas inscrito
    poly_a = np.mod(ang, math.pi / 4.0) - math.pi / 8.0
    edge_r = 0.69 * math.cos(math.pi / 8.0) / np.maximum(0.2, np.cos(poly_a))
    poly1 = np.exp(-((r - edge_r) / 0.014) ** 2)
    # Triángulos cruzados internos (sello mítico)
    tri1_a = np.mod(ang, 2.0 * math.pi / 3.0) - math.pi / 3.0
    tri1_r = 0.44 * math.cos(math.pi / 3.0) / np.maximum(0.15, np.cos(tri1_a))
    tri2_a = np.mod(ang + math.pi / 3.0, 2.0 * math.pi / 3.0) - math.pi / 3.0
    tri2_r = 0.44 * math.cos(math.pi / 3.0) / np.maximum(0.15, np.cos(tri2_a))
    hexagram = np.maximum(np.exp(-((r - tri1_r) / 0.015) ** 2), np.exp(-((r - tri2_r) / 0.015) ** 2)) * (r <= 0.72)
    # Núcleo sutil + muescas cardinales
    notches = np.clip(np.cos(ang * 8.0) ** 24, 0.0, 1.0) * np.clip(1.0 - np.abs(r - 0.91) / 0.055, 0.0, 1.0)
    core = np.exp(-(r / 0.14) ** 2) * 0.75
    alpha = np.clip(np.maximum.reduce([r_outer, r_mid * 0.95, r_inner * 0.9, glyph * 0.95, poly1 * 0.85, hexagram * 0.9, notches, core]), 0.0, 1.0)
    alpha *= np.clip((0.99 - r) * 14.0, 0.0, 1.0)
    return pack_white(alpha)


def make_soft_smoke() -> np.ndarray:
    x, y, r, _ = grid()
    n = fbm((3, 6, 12, 24), weights=(0.45, 0.28, 0.17, 0.10), seed=205)
    radial = np.clip(1.0 - r * 1.05, 0.0, 1.0) ** 1.4
    alpha = radial * np.clip((n - 0.20) * 1.65, 0.0, 1.0)
    alpha = np.clip(alpha * 1.35, 0.0, 1.0)
    # Sombreado suave vertical para volumen natural con LightInfluence = 1
    shade = np.clip(0.58 + 0.32 * (1.0 - y) * 0.5 + 0.16 * (n - 0.5), 0.35, 1.0)
    return pack_white(alpha, shade)


def make_energy_spark() -> np.ndarray:
    x, y, r, _ = grid()
    # Estela direccional afilada (horizontal) + halo suave
    streak = np.exp(-((x / 0.88) ** 2 + (y / 0.085) ** 2))
    star_v = np.exp(-((x / 0.06) ** 2 + (y / 0.42) ** 2))
    halo = np.exp(-(r / 0.24) ** 2) * 0.75
    alpha = np.clip(np.maximum.reduce([streak, star_v * 0.85, halo]), 0.0, 1.0)
    alpha *= np.clip((0.98 - r) * 6.0, 0.0, 1.0)
    return pack_white(alpha)


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    builders = {
        "vetto_beast_aura.png": make_beast_aura,
        "vetto_claw_slash.png": make_claw_slash,
        "vetto_curse_sigil.png": make_curse_sigil,
        "vetto_rune_circle.png": make_rune_circle,
        "vetto_soft_smoke.png": make_soft_smoke,
        "vetto_energy_spark.png": make_energy_spark,
    }
    for filename, fn in builders.items():
        rgba = fn()
        path = OUT_DIR / filename
        write_png_rgba(path, rgba)
        print(f"SAVED {filename}: {path.stat().st_size} bytes, alpha_max={rgba[..., 3].max():.2f}")


if __name__ == "__main__":
    main()
