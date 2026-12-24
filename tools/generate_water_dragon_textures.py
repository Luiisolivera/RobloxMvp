"""Genera 4 texturas 512x512 RGBA de agua líquida custom (roblox-vfx) con numpy en Blender 5.3.

Salidas en art/Bosses/Zabuza/VFX/Textures/:
- water_stream.png: corriente turbulenta seamless con vetas de espuma orgánica (Beam/Trail)
- water_splash.png: estallido orgánico de agua con lenguas afiladas y gotas (ParticleEmitter)
- water_mist.png: nube de rocío/espuma marina con bordes fibrosos (ParticleEmitter)
- water_wave_ring.png: anillo irregular de ola rompiendo con cresta de espuma (Ground wave)
"""
from __future__ import annotations

import math
from pathlib import Path

import bpy
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
OUT_DIR = ROOT / "art" / "Bosses" / "Zabuza" / "VFX" / "Textures"
OUT_DIR.mkdir(parents=True, exist_ok=True)
REVIEW_PATH = Path(
    r"C:\Users\Usuario 1\.gemini\antigravity\brain\a8111826-114e-4329-a50b-67ba3f81fdf1\scratch\water_textures_review.png"
)
REVIEW_PATH.parent.mkdir(parents=True, exist_ok=True)

SIZE = 512


def _hash2d(ix: np.ndarray, iy: np.ndarray, seed: int) -> np.ndarray:
    h = (ix.astype(np.int64) * 374761393 + iy.astype(np.int64) * 668265263 + seed * 2147483647) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((h ^ (h >> 16)).astype(np.float32)) / 4294967295.0


def value_noise(x: np.ndarray, y: np.ndarray, period_x: int = 0, period_y: int = 0, seed: int = 0) -> np.ndarray:
    x0 = np.floor(x).astype(np.int64)
    y0 = np.floor(y).astype(np.int64)
    fx = (x - x0).astype(np.float32)
    fy = (y - y0).astype(np.float32)
    ux = fx * fx * (3.0 - 2.0 * fx)
    uy = fy * fy * (3.0 - 2.0 * fy)
    x1 = x0 + 1
    y1 = y0 + 1
    if period_x > 0:
        x0 = x0 % period_x
        x1 = x1 % period_x
    if period_y > 0:
        y0 = y0 % period_y
        y1 = y1 % period_y
    a = _hash2d(x0, y0, seed)
    b = _hash2d(x1, y0, seed)
    c = _hash2d(x0, y1, seed)
    d = _hash2d(x1, y1, seed)
    return a + (b - a) * ux + (c - a) * uy + (a - b - c + d) * ux * uy


def fbm(x: np.ndarray, y: np.ndarray, octaves: int = 5, period_x: int = 0, period_y: int = 0, seed: int = 1) -> np.ndarray:
    total = np.zeros_like(x, dtype=np.float32)
    amp = 0.5
    norm = 0.0
    freq = 1
    for i in range(octaves):
        px = period_x * freq if period_x > 0 else 0
        py = period_y * freq if period_y > 0 else 0
        total += amp * value_noise(x * freq, y * freq, px, py, seed + i * 31)
        norm += amp
        amp *= 0.5
        freq *= 2
    return total / max(norm, 1e-6)


def smoothstep(edge0: float | np.ndarray, edge1: float | np.ndarray, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - edge0) / np.maximum(edge1 - edge0, 1e-6), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def save_rgba(path: Path, rgba: np.ndarray) -> None:
    h, w, _ = rgba.shape
    img = bpy.data.images.new(path.stem, width=w, height=h, alpha=True)
    # Blender espera float32 bottom-up
    out = np.clip(rgba[::-1], 0.0, 1.0).astype(np.float32)
    img.pixels.foreach_set(out.ravel())
    img.filepath_raw = str(path)
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    print(f"SAVED_TEX: {path} ({path.stat().st_size} bytes)", flush=True)


def make_water_stream() -> np.ndarray:
    """Corriente turbulenta horizontalmente seamless con vetas de espuma blanca."""
    u = np.linspace(0.0, 1.0, SIZE, endpoint=False, dtype=np.float32)
    v = np.linspace(0.0, 1.0, SIZE, endpoint=True, dtype=np.float32)
    uu, vv = np.meshgrid(u, v)

    # Perfil transversal: cuerpo más denso al centro, bordes rotos líquidos
    edge_dist = np.abs(vv - 0.5) * 2.0
    warp = (fbm(uu * 4.0, vv * 6.0, octaves=4, period_x=4, seed=11) - 0.5) * 0.28
    # Vetas estiradas en dirección del flujo (U)
    streak_a = fbm(uu * 3.0, (vv + warp) * 14.0, octaves=5, period_x=3, seed=23)
    streak_b = fbm((uu + 0.37) * 6.0, (vv - warp * 0.7) * 22.0, octaves=4, period_x=6, seed=41)
    ridge = 1.0 - np.abs(streak_a * 2.0 - 1.0)
    foam = smoothstep(0.56, 0.90, ridge * 0.75 + streak_b * 0.45)

    body_mask = 1.0 - smoothstep(0.28, 0.96, edge_dist + (streak_a - 0.5) * 0.65)
    alpha = np.clip(body_mask * (0.28 + 0.55 * np.power(streak_a, 1.35) + 0.52 * foam), 0.0, 1.0)

    # RGB blanco/hielo tintable en Roblox (contraste interno marcado para evitar bloques planos)
    r = np.clip(0.42 + 0.58 * foam + 0.14 * streak_b, 0.0, 1.0)
    g = np.clip(0.76 + 0.24 * foam + 0.08 * streak_b, 0.0, 1.0)
    b = np.clip(0.94 + 0.06 * foam, 0.0, 1.0)
    return np.stack([r, g, b, alpha], axis=-1)


def make_water_splash() -> np.ndarray:
    """Estallido líquido orgánico con lenguas afiladas y gotas sueltas alrededor."""
    c = np.linspace(-1.0, 1.0, SIZE, dtype=np.float32)
    xx, yy = np.meshgrid(c, c)
    rad = np.sqrt(xx * xx + yy * yy) + 1e-6
    ang = np.arctan2(yy, xx)

    # Coordenadas periódicas en ángulo para lenguas radiales afiladas (sin simetría de 4 puntas)
    ax = np.cos(ang + 0.4) * 3.1 + np.sin(ang * 2.0) * 0.55
    ay = np.sin(ang + 0.4) * 3.1 + np.cos(ang * 3.0) * 0.45
    tongues = fbm(ax + 4.3, ay + 2.7, octaves=4, seed=53)
    fine = fbm(xx * 5.6 + 9.0, yy * 5.6 + 9.0, octaves=5, seed=71)

    reach = 0.24 + 0.56 * np.power(np.clip(tongues, 0.0, 1.0), 1.35) + (fine - 0.5) * 0.16
    main_mask = 1.0 - smoothstep(reach - 0.08, reach + 0.03, rad)

    # Anillo de salpicadura hueca interna (aspecto de agua proyectada, no bola sólida)
    inner_cut = smoothstep(0.06, 0.34, rad + (fine - 0.5) * 0.20)
    splash = np.clip(main_mask * (0.45 + 0.55 * inner_cut) * (0.72 + 0.45 * fine), 0.0, 1.0)

    # Gotas sueltas proyectadas fuera del borde
    drop_noise = fbm(xx * 11.0 + 20.0, yy * 11.0 + 20.0, octaves=3, seed=97)
    drop_zone = smoothstep(0.28, 0.45, rad) * (1.0 - smoothstep(0.75, 0.96, rad))
    drops = smoothstep(0.68, 0.80, drop_noise) * drop_zone

    alpha = np.clip(np.maximum(splash, drops), 0.0, 1.0)
    # Limpiar bordes para evitar cuadros visibles en ParticleEmitter
    border_fade = 1.0 - smoothstep(0.86, 0.99, np.maximum(np.abs(xx), np.abs(yy)))
    alpha *= border_fade

    crest = smoothstep(0.42, 0.88, fine * 0.7 + tongues * 0.45)
    r = np.clip(0.68 + 0.32 * crest + 0.20 * drops, 0.0, 1.0)
    g = np.clip(0.88 + 0.12 * crest + 0.10 * drops, 0.0, 1.0)
    b = np.ones_like(r)
    return np.stack([r, g, b, alpha], axis=-1)


def make_water_mist() -> np.ndarray:
    """Nube fibrosa de rocío/espuma marina suave con textura orgánica."""
    c = np.linspace(-1.0, 1.0, SIZE, dtype=np.float32)
    xx, yy = np.meshgrid(c, c)
    rad = np.sqrt(xx * xx + yy * yy)

    wx = (fbm(xx * 2.5 + 4.0, yy * 2.5 + 1.0, octaves=4, seed=103) - 0.5) * 0.45
    wy = (fbm(xx * 2.5 + 8.0, yy * 2.5 + 6.0, octaves=4, seed=127) - 0.5) * 0.45
    n1 = fbm((xx + wx) * 3.4 + 5.0, (yy + wy) * 3.4 + 5.0, octaves=5, seed=149)
    n2 = fbm((xx - wx * 0.6) * 7.2 + 12.0, (yy - wy * 0.6) * 7.2 + 12.0, octaves=4, seed=173)

    falloff = 1.0 - smoothstep(0.20, 0.92, rad + (n1 - 0.5) * 0.32)
    wisps = smoothstep(0.28, 0.82, n1 * 0.68 + n2 * 0.42)
    alpha = np.clip(falloff * wisps * 1.15, 0.0, 1.0)

    r = np.clip(0.62 + 0.38 * n2, 0.0, 1.0)
    g = np.clip(0.84 + 0.16 * n2, 0.0, 1.0)
    b = np.clip(0.95 + 0.05 * n2, 0.0, 1.0)
    return np.stack([r, g, b, alpha], axis=-1)


def make_water_wave_ring() -> np.ndarray:
    """Anillo irregular de ola rompiendo con cresta de espuma brillante."""
    c = np.linspace(-1.0, 1.0, SIZE, dtype=np.float32)
    xx, yy = np.meshgrid(c, c)
    rad = np.sqrt(xx * xx + yy * yy) + 1e-6
    ang = np.arctan2(yy, xx)

    ax = np.cos(ang) * 3.2
    ay = np.sin(ang) * 3.2
    n_ang = fbm(ax + 5.0, ay + 5.0, octaves=4, seed=211)
    n_fine = fbm(xx * 8.0 + 15.0, yy * 8.0 + 15.0, octaves=5, seed=233)

    r_center = 0.64 + (n_ang - 0.5) * 0.16
    dist = np.abs(rad - r_center)
    width = 0.16 + 0.08 * n_fine
    ring = 1.0 - smoothstep(0.0, width, dist)
    breakup = smoothstep(0.22, 0.72, n_fine * 0.7 + (1.0 - dist / np.maximum(width, 1e-4)) * 0.55)

    # Gotas externas rompiendo hacia afuera
    outer_zone = smoothstep(r_center + 0.04, r_center + 0.14, rad) * (1.0 - smoothstep(0.82, 0.96, rad))
    spray = smoothstep(0.62, 0.80, n_fine) * outer_zone

    alpha = np.clip(np.maximum(ring * breakup, spray * 0.85), 0.0, 1.0)
    border = 1.0 - smoothstep(0.88, 0.99, rad)
    alpha *= border

    crest = smoothstep(0.08, 0.0, dist)
    r = np.clip(0.58 + 0.42 * crest + 0.15 * n_fine, 0.0, 1.0)
    g = np.clip(0.85 + 0.15 * crest + 0.08 * n_fine, 0.0, 1.0)
    b = np.ones_like(r)
    return np.stack([r, g, b, alpha], axis=-1)


def main() -> None:
    specs = [
        ("water_stream.png", make_water_stream()),
        ("water_splash.png", make_water_splash()),
        ("water_mist.png", make_water_mist()),
        ("water_wave_ring.png", make_water_wave_ring()),
    ]
    for fname, arr in specs:
        save_rgba(OUT_DIR / fname, arr)

    # Hoja de revisión 2x2 sobre fondo azul marino oscuro
    bg = np.array([0.04, 0.08, 0.14], dtype=np.float32)
    sheet = np.zeros((SIZE * 2, SIZE * 2, 4), dtype=np.float32)
    sheet[:, :, :3] = bg
    sheet[:, :, 3] = 1.0
    for idx, (_, arr) in enumerate(specs):
        r, c = divmod(idx, 2)
        y0, x0 = r * SIZE, c * SIZE
        a = arr[:, :, 3:4]
        rgb = arr[:, :, :3] * a + bg * (1.0 - a)
        sheet[y0 : y0 + SIZE, x0 : x0 + SIZE, :3] = rgb
    save_rgba(REVIEW_PATH, sheet)
    print(f"REVIEW_SHEET: {REVIEW_PATH}", flush=True)


if __name__ == "__main__":
    main()
