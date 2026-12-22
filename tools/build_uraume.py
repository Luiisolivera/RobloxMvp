"""Uraume (Jujutsu Kaisen) sobre la plantilla base R6 de 17 huesos.
Ejecutar con Blender 5.3 en segundo plano:
  blender --background --factory-startup --python-exit-code 1 --python tools/build_uraume.py
"""
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from r6_body import *

out = ROOT / "art/Bosses/Uraume"

# Paleta extraída de la lámina de referencia oficial (piel pálida, bob blanco plateado,
# mechón carmesí, kosode blanco, kesa carbón, hakama púrpura con pliegues y zori beige).
palette = dict(
    skin="FCEAD9",
    skin_shade="E4C8B4",
    white="F7F8FA",
    white_shade="D4D8E2",
    kesa="26282F",
    kesa_dark="16171C",
    kesa_edge="3A3D47",
    hakama="532C52",
    hakama_dark="2C142D",
    hakama_light="6D3E6B",
    hair="ECEEF3",
    hair_shade="C8CDD8",
    hair_deep="989EAD",
    red="CE2028",
    red_dark="9E151C",
    eye="9474AE",
    eye_dark="503468",
    sclera="FFFFFF",
    sandal="CFC09A",
    sole="3B332C",
    ink="19161F",
)

# Parámetros globales de silueta para mantener consistencia con build_uraume_r15.py.
ARM_X = 2.42
ARM_Z = 6.33
HIP_Z = 3.52

# Curva maestra compartida del bob para que casco, mechones rojos y líneas traseras coincidan.
BOB_LEVELS = [
    # (z, w_side, d_back, y_center)
    (7.04, 1.33, 1.25, 0.14),
    (7.24, 1.45, 1.35, 0.14),
    (7.64, 1.52, 1.42, 0.12),
    (8.18, 1.54, 1.44, 0.10),
    (8.68, 1.49, 1.40, 0.08),
    (9.08, 1.36, 1.28, 0.06),
    (9.38, 1.12, 1.07, 0.05),
    (9.60, 0.72, 0.69, 0.04),
    (9.72, 0.28, 0.27, 0.04),
]


def interp_bob(z):
    """Interpolación lineal exacta de (w_side, d_back, y_center) del cabello bob."""
    if z <= BOB_LEVELS[0][0]:
        return BOB_LEVELS[0][1:]
    if z >= BOB_LEVELS[-1][0]:
        return BOB_LEVELS[-1][1:]
    for a, c in zip(BOB_LEVELS, BOB_LEVELS[1:]):
        if a[0] <= z <= c[0]:
            t = (z - a[0]) / (c[0] - a[0])
            return (
                a[1] + (c[1] - a[1]) * t,
                a[2] + (c[2] - a[2]) * t,
                a[3] + (c[3] - a[3]) * t,
            )
    return BOB_LEVELS[-1][1:]


def bob_point(ang, z, radial_offset=0.0):
    """Punto 3D sobre la superficie del bob en ángulo `ang` (0=frente -Y, pi=nuca +Y)."""
    w, d, yc = interp_bob(z)
    sx = math.copysign(abs(sin(ang)) ** 0.88, sin(ang))
    cy = math.copysign(abs(cos(ang)) ** 0.88, cos(ang))
    return (sx * (w + radial_offset), yc - cy * (d + radial_offset), z)


def ellipse(x, y, z, w, d, n=32, exponent=1.0):
    def f(q):
        return math.copysign(abs(q) ** exponent, q)
    return [(x + w * f(sin(i * tau / n)), y - d * f(cos(i * tau / n)), z) for i in range(n)]


def line_on_y(points, width, y_pos, thickness=0.014, color="ink"):
    """Trazo afilado sobre planos frontales/traseros en el eje Y."""
    pts = list(map(Vector, points))
    pairs = []
    for i, p in enumerate(pts):
        d = pts[min(i + 1, len(pts) - 1)] - pts[max(0, i - 1)]
        if d.length < 1e-6:
            d = Vector((1, 0))
        r = Vector((-d.y, d.x)).normalized() * width * (0.25 if i in (0, len(pts) - 1) else 1.0)
        pairs.append((p + r, p - r))
    b.plate([p[0] for p in pairs] + [p[1] for p in reversed(pairs)], y_pos, thickness, color)


def face_and_head():
    b.group("HeadAndHair")
    # Cabeza redondeada anime con suave superelipse (coordenadas estilo Kabuto).
    b.part("Head", "Head")
    head_rings = [
        ellipse(0, -0.02, z, w, d, 44, 0.72)
        for z, w, d in [
            (6.82, 0.36, 0.44),
            (6.95, 0.68, 0.74),
            (7.14, 0.96, 0.92),
            (7.42, 1.12, 1.04),
            (7.80, 1.18, 1.08),
            (8.30, 1.19, 1.09),
            (8.84, 1.11, 1.00),
            (9.20, 0.80, 0.74),
            (9.35, 0.36, 0.34),
        ]
    ]
    b.loft(head_rings, "skin")
    # Cuello corto para unir limpiamente la cabeza al cuello del kosode.
    b.tube((0, 0.02, 6.70), (0, 0.00, 7.12), 0.46, "skin", 20, 0.44)

    # Detalles faciales serenos: cejas finas, nariz mínima y boca neutra.
    b.part("Face", "Head")
    for s in (-1, 1):
        # Cejas rectas limpias justo debajo del flequillo.
        b.plate(
            [
                (s * 0.21, 8.275),
                (s * 0.77, 8.268),
                (s * 0.77, 8.315),
                (s * 0.21, 8.322),
            ],
            -1.086,
            0.026,
            "ink",
        )
    # Sutil marca de nariz centrada.
    b.plate([(-0.036, 7.66), (0.036, 7.66), (0.028, 7.70), (-0.028, 7.70)], -1.080, 0.016, "skin_shade")
    # Boca pequeña y seria (recta neutra).
    b.plate(
        [
            (-0.18, 7.365),
            (-0.07, 7.372),
            (0.07, 7.372),
            (0.18, 7.365),
            (0.18, 7.338),
            (0.07, 7.345),
            (-0.07, 7.345),
            (-0.18, 7.338),
        ],
        -1.052,
        0.024,
        "ink",
    )

    # Ojos lavanda entrecerrados con expresión calma/estoica.
    b.part("Eyes", "Head")
    for s in (-1, 1):
        def eye_patch(pts, y_val, col, depth=0.016):
            b.plate([(s * x, z) for x, z in pts], y_val, depth, col)

        # Esclerótica (almendrada baja y horizontal).
        eye_patch([(0.20, 8.03), (0.28, 8.15), (0.50, 8.175), (0.74, 8.14), (0.81, 8.02), (0.70, 7.93), (0.34, 7.93)], -1.086, "sclera", 0.014)
        # Iris lavanda medio.
        eye_patch([(0.34, 8.14), (0.67, 8.14), (0.69, 8.01), (0.61, 7.935), (0.40, 7.935), (0.32, 8.01)], -1.096, "eye", 0.012)
        # Zona superior oscura del iris.
        eye_patch([(0.34, 8.14), (0.67, 8.14), (0.67, 8.055), (0.59, 8.005), (0.42, 8.005), (0.34, 8.055)], -1.104, "eye_dark", 0.012)
        # Pupila central.
        eye_patch([(0.44, 8.08), (0.57, 8.08), (0.57, 7.99), (0.44, 7.99)], -1.110, "ink", 0.010)
        # Brillo pequeño y frío.
        eye_patch([(0.405, 8.08), (0.465, 8.08), (0.465, 8.032), (0.405, 8.032)], -1.115, "sclera", 0.008)
        # Pestaña superior gruesa con ligera caída tranquila hacia afuera.
        eye_patch(
            [(0.17, 8.02), (0.26, 8.165), (0.50, 8.205), (0.77, 8.165), (0.84, 8.04), (0.76, 8.062), (0.68, 8.128), (0.49, 8.152), (0.28, 8.118)],
            -1.118,
            "ink",
            0.016,
        )
        # Línea inferior sutil.
        eye_patch([(0.32, 7.930), (0.69, 7.930), (0.67, 7.906), (0.35, 7.906)], -1.102, "ink", 0.010)

    # --- Cabello bob blanco plateado redondeado y liso ---
    b.part("Hair", "Head")
    arc_n = 48
    outer_rings = []
    inner_rings = []
    for idx_l, (z, w, d, yc) in enumerate(BOB_LEVELS):
        # Abertura frontal limpia para el rostro; por encima de Z=8.45 se cierra con el flequillo.
        if z < 8.40:
            front_cut = math.radians(48)
        elif z < 9.10:
            front_cut = math.radians(48) * max(0.0, 1.0 - (z - 8.40) / 0.70)
        else:
            front_cut = 0.0
        s_a = front_cut
        e_a = tau - front_cut
        ring_o = []
        ring_i = []
        for k in range(arc_n):
            a = s_a + (e_a - s_a) * (k / (arc_n - 1))
            z_mod = z
            if idx_l == 0:
                # Ligeramente más bajo en las mejillas (perfil bob suave).
                dist_side = min(abs(a - math.radians(65)), abs(tau - a - math.radians(65)))
                z_mod = z - 0.06 * math.exp(-(dist_side / 0.55) ** 2)
            p_o = bob_point(a, z_mod, 0.0)
            p_i = bob_point(a, z_mod + 0.02, -0.15 if idx_l < 6 else -0.10)
            ring_o.append(p_o)
            ring_i.append(p_i)
        outer_rings.append(ring_o)
        inner_rings.append(ring_i)

    # Construir casco sólido continuo y hermético desde abajo.
    m = len(outer_rings)
    verts = [p for r in outer_rings for p in r] + [p for r in inner_rings for p in r]
    base_in = m * arc_n
    faces = []
    cols = []
    for i in range(m - 1):
        for j in range(arc_n - 1):
            a, c = i * arc_n + j, i * arc_n + j + 1
            faces.append((a, c, c + arc_n, a + arc_n))
            cols.append("hair_shade" if i == 0 else "hair")
            ai, ci = base_in + a, base_in + c
            faces.append((ai, ai + arc_n, ci + arc_n, ci))
            cols.append("hair_deep")
    # Tapa inferior del borde del bob.
    for j in range(arc_n - 1):
        faces.append((j, base_in + j, base_in + j + 1, j + 1))
        cols.append("hair_shade")
    # Tapa superior (cierre total de la coronilla).
    top_o = (m - 1) * arc_n
    top_i = base_in + top_o
    for j in range(arc_n - 1):
        faces.append((top_o + j, top_o + j + 1, top_i + j + 1, top_i + j))
        cols.append("hair")
    # Cierre frontal izquierdo y derecho del casco.
    for i in range(m - 1):
        ao, bo = i * arc_n, (i + 1) * arc_n
        faces.append((ao, bo, base_in + bo, base_in + ao))
        cols.append("hair_shade")
        ao2, bo2 = i * arc_n + (arc_n - 1), (i + 1) * arc_n + (arc_n - 1)
        faces.append((ao2, base_in + ao2, base_in + bo2, bo2))
        cols.append("hair_shade")
    b.solid(verts, faces, cols)

    # Tapa central de coronilla superior para evitar cualquier agujero en el vértice.
    b.loft([
        [(x, y + 0.04, z) for x, y, z in ellipse(0, 0, z, w, d, 32, 0.88)]
        for z, w, d in [(9.54, 0.72, 0.69), (9.66, 0.30, 0.28), (9.69, 0.06, 0.06)]
    ], ["hair", "hair"])

    # Flequillo recto frontal continuo con la curva superior de la cabeza (sin escalón horizontal).
    bang_specs = [
        (-0.98, -0.64, 8.34),
        (-0.66, -0.34, 8.38),
        (-0.36, -0.02, 8.39),
        (-0.02, 0.32, 8.38),
        (0.30, 0.64, 8.37),
        (0.62, 0.98, 8.33),
    ]
    z_levels_bang = [9.52, 9.25, 8.95, 8.65, 8.39]
    for x0, x1, z_tip in bang_specs:
        xm = (x0 + x1) * 0.5
        hw = (x1 - x0) * 0.495
        rings = []
        for idx_b, t in enumerate([0.0, 0.25, 0.52, 0.78, 1.0]):
            z = 9.48 - (9.48 - z_tip) * t
            w_b, d_b, yc_b = interp_bob(z)
            # Anclar suavemente el frente del flequillo al perfil del bob.
            curve_y = yc_b - d_b * math.sqrt(max(0.05, 1.0 - (xm / max(0.8, w_b)) ** 2))
            front_y = curve_y + 0.075
            if idx_b == 0:
                front_y += 0.14
            thick = 0.20 if idx_b < 3 else (0.14 if idx_b == 3 else 0.09)
            w_cur = hw * (0.98 if idx_b == 4 else 1.0)
            rings.append([
                (xm - w_cur, front_y + 0.03, z),
                (xm, front_y - 0.025, z),
                (xm + w_cur, front_y + 0.03, z),
                (xm + w_cur * 0.92, front_y + thick, z),
                (xm - w_cur * 0.92, front_y + thick, z),
            ])
        b.loft(rings, ["hair", "hair", "hair", "hair"])

    # Líneas verticales nítidas de separación entre los mechones del flequillo.
    for x_sep, z_tip in [(-0.65, 8.38), (-0.35, 8.41), (-0.01, 8.41), (0.31, 8.40), (0.63, 8.38)]:
        pts = []
        for t in (0.0, 0.35, 0.70, 1.0):
            z = 9.18 - (9.18 - z_tip) * t
            w_b, d_b, yc_b = interp_bob(z)
            y_f = yc_b - d_b * math.sqrt(max(0.05, 1.0 - (x_sep / max(0.8, w_b)) ** 2)) + 0.028
            pts.append(Vector((x_sep, y_f, z)))
        for p0, p1 in zip(pts, pts[1:]):
            b.tube(p0, p1, 0.014, "hair_deep", 6, 0.011)

    # Mechones laterales pegados al contorno de las mejillas (nacen dentro de la sien).
    for s in (-1, 1):
        cheek_rings = []
        for t, z, x_c, y_c, rx, ry in [
            (0.0, 8.92, 0.90, -0.62, 0.19, 0.24),
            (0.28, 8.42, 1.06, -0.70, 0.23, 0.31),
            (0.58, 7.82, 1.12, -0.71, 0.23, 0.32),
            (0.82, 7.34, 1.05, -0.71, 0.19, 0.26),
            (1.0, 7.02, 0.92, -0.68, 0.09, 0.13),
        ]:
            cheek_rings.append([
                (s * (x_c + rx * cos(j * tau / 10)), y_c + ry * sin(j * tau / 10), z)
                for j in range(10)
            ])
        b.loft(cheek_rings, ["hair", "hair", "hair", "hair_shade"])

    # Líneas curvas verticales en la parte trasera del bob (siguen el contorno exacto).
    for ang_deg in (148, 164, 180, 196, 212):
        ang = math.radians(ang_deg)
        pts = [Vector(bob_point(ang, z, 0.015)) for z in (8.98, 8.58, 8.10, 7.58, 7.12)]
        for p0, p1 in zip(pts, pts[1:]):
            b.tube(p0, p1, 0.017, "hair_deep", 6, 0.014)

    # --- Mechones teñidos carmesí ondulados a AMBOS lados (100% conformes al bob) ---
    b.part("HairStreak", "Head")
    for s in (-1, 1):
        n_u = 32
        n_v = 9
        band_out = []
        band_in = []
        for i in range(n_u):
            u = i / (n_u - 1)
            # Ángulo lateral alrededor de la cabeza: de 52° (visible al frente) a 146° (visible atrás).
            ang = s * math.radians(52 + u * 94)
            # Forma ondulada tipo reloj de arena fiel a la referencia lateral.
            wave = 0.072 * math.sin(u * tau * 1.05 - 0.45)
            half_h = (
                0.025
                + 0.115 * math.sin(u * pi) ** 0.78
                + 0.075 * math.exp(-((u - 0.25) / 0.15) ** 2)
                + 0.088 * math.exp(-((u - 0.78) / 0.15) ** 2)
            )
            z_center = 8.56 + wave - 0.05 * (u - 0.5)
            row_o = []
            row_i = []
            for j in range(n_v):
                v = -1.0 + 2.0 * (j / (n_v - 1))
                zv = z_center + v * half_h
                # Relieve bajo y ceñido sobre la superficie exacta del bob (parece tinte, no cuerno).
                bulge = 0.020 * (1.0 - 0.30 * (v * v))
                row_o.append(bob_point(ang, zv, bulge))
                row_i.append(bob_point(ang, zv, -0.05))
            band_out.append(row_o)
            band_in.append(row_i)
        verts = [p for r in band_out for p in r] + [p for r in band_in for p in r]
        base_in = n_u * n_v
        faces = []
        cols = []
        for i in range(n_u - 1):
            for j in range(n_v - 1):
                a, c = i * n_v + j, i * n_v + j + 1
                faces.append((a, c, c + n_v, a + n_v))
                cols.append("red" if 0 < j < n_v - 2 else "red_dark")
                ai, ci = base_in + a, base_in + c
                faces.append((ai, ai + n_v, ci + n_v, ci))
                cols.append("red_dark")
            for j_edge, flip in ((0, False), (n_v - 1, True)):
                a, c = i * n_v + j_edge, (i + 1) * n_v + j_edge
                ai, ci = base_in + a, base_in + c
                faces.append((a, c, ci, ai) if flip else (a, ai, ci, c))
                cols.append("red_dark")
        for i_edge, flip in ((0, False), (n_u - 1, True)):
            for j in range(n_v - 1):
                a, c = i_edge * n_v + j, i_edge * n_v + j + 1
                ai, ci = base_in + a, base_in + c
                faces.append((a, c, ci, ai) if flip else (a, ai, ci, c))
                cols.append("red_dark")
        b.solid(verts, faces, cols)


def body_and_outfit():
    # --- Kosode blanco interior (torso) ---
    b.part("Torso", "Spine")
    b.block(0, 0, 5.58, 3.10, 1.72, 2.74, "white", 0.11)
    # Triángulo de piel visible en el cuello en V (frente).
    b.plate([(-0.60, 6.96), (0.60, 6.96), (0.04, 6.26)], -0.855, 0.045, "skin")

    # Solapas blancas cruzadas del kosode (lado -X cruza por encima hacia +X).
    b.part("Collar", "Spine")
    b.plate([(0.78, 6.96), (0.46, 6.96), (-0.08, 6.18), (0.10, 6.08)], -0.878, 0.055, "white")
    line_on_y([(0.48, 6.94), (-0.02, 6.20)], 0.024, -0.909, 0.018, "ink")
    line_on_y([(0.76, 6.94), (0.12, 6.09)], 0.020, -0.909, 0.018, "white_shade")

    b.plate([(-0.80, 6.96), (-0.46, 6.96), (0.48, 5.82), (0.18, 5.66)], -0.896, 0.062, "white")
    line_on_y([(-0.48, 6.95), (0.02, 6.32), (0.45, 5.80)], 0.026, -0.931, 0.018, "ink")
    line_on_y([(-0.78, 6.94), (-0.28, 6.28), (0.19, 5.68)], 0.022, -0.931, 0.018, "white_shade")

    # Borde blanco del cuello por detrás (espalda).
    b.block(0, 0.85, 6.84, 1.38, 0.14, 0.24, "white_shade", 0.05)

    # --- Kesa negra diagonal (parte superior en Spine) ---
    b.part("KesaUpper", "Spine")
    b.block(0, 0, 4.74, 3.24, 1.88, 1.12, "kesa", 0.11)
    # Tira diagonal frontal (hombro izquierdo +X -> cintura derecha -X).
    b.plate([
        (1.62, 4.86), (1.62, 6.98), (0.76, 6.98),
        (-0.44, 5.68), (-1.62, 5.10), (-1.62, 4.62),
    ], -0.905, 0.13, "kesa")
    # Hombro izquierdo cubierto completamente (+X).
    b.block(1.16, 0.0, 6.88, 0.96, 1.92, 0.28, "kesa", 0.09)
    b.block(1.56, 0.0, 5.95, 0.20, 1.88, 2.02, "kesa", 0.06)
    # Tira diagonal trasera.
    b.plate([
        (1.62, 4.86), (1.62, 6.98), (0.70, 6.98),
        (-0.56, 5.74), (-1.62, 5.02), (-1.62, 4.62),
    ], 0.905, 0.13, "kesa")

    # Pliegues y bordes pegados limpiamente a la superficie del kesa.
    b.part("KesaFolds", "Spine")
    line_on_y([(0.76, 6.95), (-0.42, 5.68), (-1.56, 5.10)], 0.034, -0.966, 0.018, "ink")
    for pts in [
        [(0.96, 6.80), (0.56, 5.90), (0.36, 5.12)],
        [(1.28, 6.70), (0.86, 5.78), (0.60, 5.04)],
        [(0.24, 5.74), (0.38, 5.16), (0.30, 4.30)],
        [(-0.22, 5.44), (0.28, 5.08), (-0.18, 4.32)],
        [(-1.02, 5.06), (0.18, 4.98), (-0.82, 4.26)],
    ]:
        line_on_y(pts, 0.026, -0.964, 0.016, "kesa_dark")
    line_on_y([(0.70, 6.95), (-0.54, 5.74), (-1.56, 5.02)], 0.034, 0.966, 0.018, "ink")
    for pts in [
        [(0.96, 6.78), (0.56, 5.82), (0.30, 4.86)],
        [(0.22, 5.82), (-0.34, 5.20), (-0.98, 4.78)],
        [(1.20, 5.58), (0.76, 4.92), (0.66, 4.24)],
    ]:
        line_on_y(pts, 0.026, 0.964, 0.016, "kesa_dark")

    # --- Faldón inferior del kesa (en Root, cubre cintura y tope del hakama) ---
    b.part("KesaLower", "Root")
    skirt_rings = [
        ellipse(0, 0, z, w, d, 32, 0.24)
        for z, w, d in [
            (2.80, 1.74, 1.07),
            (3.18, 1.70, 1.03),
            (3.62, 1.66, 0.98),
            (4.12, 1.62, 0.94),
            (4.26, 1.61, 0.93),
        ]
    ]
    b.loft(skirt_rings, ["kesa_dark", "kesa", "kesa", "kesa"])
    # Pliegues integrados al contorno (sin flotar en perfiles).
    line_on_y([(0.30, 4.20), (0.34, 3.55), (0.38, 2.86)], 0.028, -1.035, 0.022, "kesa_dark")
    line_on_y([(-0.46, 4.20), (-0.54, 3.52), (-0.60, 2.86)], 0.022, -1.035, 0.020, "kesa_edge")
    line_on_y([(0.66, 4.20), (0.68, 3.54), (0.72, 2.86)], 0.026, 1.035, 0.022, "kesa_dark")
    line_on_y([(-0.44, 4.20), (-0.50, 3.52), (-0.56, 2.86)], 0.022, 1.035, 0.020, "kesa_edge")

    # --- Mangas anchas cuadradas asimétricas y manos ---
    # .L (+X) = manga NEGRA | .R (-X) = manga BLANCA.
    for s, side in SIDES:
        x = s * ARM_X
        sleeve_col = "kesa" if s > 0 else "white"
        sleeve_shade = "kesa_dark" if s > 0 else "white_shade"
        sleeve_line = "kesa_dark" if s > 0 else "ink"

        b.part("Arm" + side, arm_skin(side), arm_bind(s))
        sleeve_rings = [
            ellipse(x, 0, z, w, d, 24, 0.20)
            for z, w, d in [
                (4.02, 0.90, 0.94),
                (4.08, 0.91, 0.95),
                (4.80, 0.89, 0.93),
                (5.15, 0.88, 0.92),
                (5.54, 0.87, 0.91),
                (6.48, 0.86, 0.90),
                (6.88, 0.84, 0.88),
                (6.95, 0.72, 0.76),
            ]
        ]
        b.loft(sleeve_rings, [sleeve_shade, sleeve_col, sleeve_col, sleeve_col, sleeve_col, sleeve_col, sleeve_col])
        b.block(x, 0, 4.04, 1.62, 1.68, 0.14, sleeve_shade, 0.06)
        b.block(x, 0, 3.74, 1.24, 1.22, 0.56, "skin", 0.14)
        for fy in (-0.932, 0.932):
            line_on_y([(x - 0.52 * s, 4.30), (x + 0.10 * s, 4.22)], 0.020, fy, 0.016, sleeve_line)

    # --- Hakama púrpura con pliegues 3D esculpidos pronunciados ---
    for s, side in SIDES:
        b.part("Leg" + side, leg_skin(side))
        z_levels = [0.90, 0.96, 1.38, 1.78, 2.18, 2.86, 3.54]
        n_ring = 40
        rings = []
        for idx_z, z in enumerate(z_levels):
            t = (3.54 - z) / (3.54 - 0.90)
            xc = s * (0.86 + 0.08 * t)
            hw = 0.85 + 0.10 * t
            # La parte oculta superior del muslo se estrecha levemente dentro del kesa para reducir clipping al caminar.
            hd_base = 0.86 + 0.12 * t
            hd = hd_base * (0.82 if z >= 3.40 else (0.90 if z >= 2.80 else 1.0))
            ring = []
            for j in range(n_ring):
                a = j * tau / n_ring
                u = math.copysign(abs(sin(a)) ** 0.28, sin(a))
                v = math.copysign(abs(cos(a)) ** 0.28, cos(a))
                pleat_amp = 0.0
                if abs(v) > 0.55 and idx_z < len(z_levels) - 1:
                    pleat_amp = (0.055 + 0.032 * t) * math.cos(u * pi * 3.5)
                px = xc + hw * u
                py = -hd * v - math.copysign(pleat_amp, v)
                ring.append((px, py, z))
            rings.append(ring)

        verts = sum(rings, [])
        faces = [tuple(reversed(range(n_ring)))]
        cols = ["hakama_dark"]
        for i in range(len(rings) - 1):
            for j in range(n_ring):
                a, c = i * n_ring + j, i * n_ring + (j + 1) % n_ring
                faces.append((a, c, c + n_ring, a + n_ring))
                ang = (j + 0.5) * tau / n_ring
                u = math.copysign(abs(sin(ang)) ** 0.28, sin(ang))
                v = math.copysign(abs(cos(ang)) ** 0.28, cos(ang))
                wave = math.cos(u * pi * 3.5)
                if abs(v) > 0.55 and wave < -0.25:
                    cols.append("hakama_dark")
                elif abs(v) > 0.55 and wave > 0.45:
                    cols.append("hakama_light")
                else:
                    cols.append("hakama")
        faces.append(tuple(range(n_ring * (len(rings) - 1), n_ring * len(rings))))
        cols.append("hakama")
        b.solid(verts, faces, cols)

    # --- Pies: tobillo, calcetín blanco tabi y sandalia zori con correa púrpura ---
    for s, side in SIDES:
        b.part("Foot" + side, "Foot" + side)
        xf = s * 0.94
        b.block(xf, -0.02, 0.84, 1.18, 1.24, 0.42, "skin", 0.10)
        b.block(xf, -0.06, 0.46, 1.26, 1.48, 0.48, "white", 0.10)
        b.block(xf, -0.08, 0.045, 1.48, 1.78, 0.09, "sole", 0.04)
        b.block(xf, -0.08, 0.16, 1.46, 1.76, 0.14, "sandal", 0.05)
        for side_strap in (-1, 1):
            b.tube((xf - s * 0.06, -0.78, 0.24), (xf + side_strap * 0.66, -0.18, 0.22), 0.068, "hakama", 8, 0.062)
            b.tube((xf - s * 0.06, -0.76, 0.21), (xf - s * 0.06, -0.84, 0.26), 0.062, "hakama_dark", 8)


def pose():
    for s, side in SIDES:
        arm = b.rig.pose.bones["UpperArm" + side]
        q = arm.bone.matrix_local.to_quaternion()
        arm.rotation_quaternion = q.inverted() @ Quaternion((0, 1, 0), s * pi / 2) @ q
    bpy.context.view_layer.update()


def review():
    sc = bpy.context.scene
    cam = bpy.data.cameras.new("Review")
    camera = bpy.data.objects.new("Review", cam)
    sc.collection.objects.link(camera)
    sc.camera = camera
    cam.type = "ORTHO"
    sc.world = bpy.data.worlds.new("Studio")
    sc.world.color = (0.88, 0.89, 0.92)
    sc.display.shading.background_type = "WORLD"
    sc.display.shading.studio_light = "paint.sl"
    sc.display.shading.show_cavity = False
    sc.display.shading.object_outline_color = (0.004, 0.004, 0.008)
    sc.display.render_aa = "8"
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGB"
    views = [
        ("Front", 0.0, 4.95, 11.2, 640, 880),
        ("ThreeQuarter", -0.58, 4.95, 11.4, 680, 880),
        ("Back", pi, 4.95, 11.2, 640, 880),
        ("ProfileRight", -pi / 2, 4.95, 11.2, 640, 880),
        ("ProfileLeft", pi / 2, 4.95, 11.2, 640, 880),
        ("Face", 0.0, 8.20, 3.80, 720, 720),
    ]
    for name, a, h, w, rx, ry in views:
        axis = Vector((sin(a), -cos(a), 0))
        camera.location = axis * 23 + Vector((0, 0, h))
        camera.rotation_euler = (-axis).to_track_quat("-Z", "Y").to_euler()
        sc.render.resolution_x = rx
        sc.render.resolution_y = ry
        cam.ortho_scale = w
        sc.render.filepath = str(out / (name + ".png"))
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    assert bpy.app.background
    out.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    b = Builder(out, palette)
    bpy.context.view_layer.objects.active = b.rig
    bpy.ops.object.mode_set(mode="EDIT")
    bones = b.rig.data.edit_bones
    bones["Mantle"].head = (0.0, -0.92, 4.10)
    bones["Mantle"].tail = (0.0, -0.98, 2.86)
    bones["Mane"].head = (0.0, 0.85, 8.60)
    bones["Mane"].tail = (0.0, 1.38, 7.12)
    bpy.ops.object.mode_set(mode="OBJECT")

    face_and_head()
    body_and_outfit()
    b.finish()

    for obj_name in ("Head", "Hair", "HairStreak"):
        for f in bpy.data.objects[obj_name].data.polygons:
            f.use_smooth = True

    configure()
    pose()
    bpy.ops.wm.save_as_mainfile(filepath=str(out / "Uraume.blend"), compress=True)

    for p in b.rig.pose.bones:
        p.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    bpy.ops.export_scene.fbx(
        filepath=str(out / "Uraume.fbx"),
        axis_forward="Z",
        axis_up="Y",
        apply_scale_options="FBX_SCALE_UNITS",
        add_leaf_bones=False,
        bake_anim=False,
        path_mode="COPY",
        embed_textures=True,
        use_triangles=True,
        use_mesh_modifiers=False,
    )
    bpy.ops.export_scene.gltf(
        filepath=str(out / "Uraume.glb"),
        export_format="GLB",
        export_animations=False,
    )

    pose()
    review()
    print("OK: Uraume.blend, Uraume.fbx, Uraume.glb, Outfit.png y 6 renders generados en", out)
