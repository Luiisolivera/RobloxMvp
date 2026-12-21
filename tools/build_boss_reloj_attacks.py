"""Produce los clips editables de BossReloj. Ejecutar desde la raíz con Python."""
from pathlib import Path
import math

from build_boss_reloj import O, V, frame, item, root, write_xml, xml
from build_boss_reloj_idle import degrees


# Tiempo, torso XYZ, brazo/codo derechos, ángulo del báculo X/Z,
# brazo/codo izquierdos, apertura de las alas y giro del halo.
REST = (0,) * 11
MOVES = {
    "Pulso": (3.4, (1.6,), [
        (.65, 6, -9, 3, 28, 38, 35, -31, 14, 16, -9, -12),
        (1.32, 8, -14, 4, 67, 51, 49, -27, 28, 42, -16, -22),
        (1.48, 6, -12, 3, 66, 47, 48, -27, 26, 39, -15, -22),
        (1.60, -7, 4, -2, 6, 8, 7, -4, 11, 13, 17, 6),
        (1.78, -5, 3, -1, 9, 10, 9, -6, 9, 12, 21, 10),
        (2.35, -3, 2, 0, 8, 6, 9, -4, 6, 11, 8, 4)]),
    "Segundero": (2.45, (1.25,), [
        (.54, 4, -20, 4, 26, 48, 33, -34, 36, 22, -6, -18),
        (1.07, 6, -26, 6, 33, 61, 39, -42, 48, 26, -11, -28),
        (1.25, -9, 9, -5, 68, 9, -83, 4, -10, 12, 13, 11),
        (1.46, -7, 13, -4, 62, 6, -80, 7, -12, 10, 10, 13),
        (1.88, -2, 8, -2, 35, 13, -52, -8, 0, 12, 6, 5)]),
    "Pendulo": (4.2, (1.4, 2.8), [
        (.75, 5, -20, 6, 40, 38, 25, -63, 12, 27, -9, -30),
        (1.19, 6, -23, 7, 48, 36, 29, -73, 19, 33, -12, -36),
        (1.40, -4, 23, -6, 60, 11, 18, 76, -9, 10, 14, 30),
        (1.74, -2, 25, -5, 58, 15, 20, 80, -6, 12, 9, 36),
        (2.56, 5, 21, -6, 54, 18, 25, 74, 8, 18, -8, 30),
        (2.80, -5, -23, 7, 44, 27, 18, -73, 51, 10, 16, -34),
        (3.06, -3, -25, 6, 39, 26, 22, -78, 49, 8, 12, -37),
        (3.60, 0, -9, 2, 16, 20, 23, -27, 18, 12, 4, -12)]),
    "Eco": (4.7, (2, 3.2), [
        (.34, -3, 7, -2, 18, 18, 28, -12, 58, 14, 3, 12),
        (.80, -6, 12, -4, 36, 20, 45, -16, 78, 5, 7, 25),
        (1.72, 7, -13, 3, 27, 55, 26, -22, 36, 82, -14, -30),
        (2.00, -4, 9, -3, 32, 32, 41, -16, 76, 9, 11, 15),
        (2.88, 6, -12, 3, 33, 59, 23, -22, 31, 84, -12, -26),
        (3.20, -6, 12, -4, 36, 20, 45, -16, 78, 5, 14, 25),
        (3.56, -3, 7, -2, 18, 18, 28, -12, 58, 14, 8, 12)]),
    "Medianoche": (6.4, (2.2, 4), [
        (.85, -6, 0, 0, 20, 57, 24, -12, 20, 57, -16, -22),
        (1.85, 9, 0, 0, 94, 40, 20, -24, 94, 40, -23, -55),
        (2.08, 8, 0, 0, 93, 39, 17, -24, 93, 39, -23, -55),
        (2.20, -2, 0, 0, 50, 10, 56, -47, 50, 10, 29, 10),
        (2.52, 0, 0, 0, 46, 13, 53, -45, 46, 13, 24, 16),
        (3.67, 8, -6, 3, 67, 56, 48, -26, 59, 62, -18, -32),
        (3.86, 7, -6, 3, 66, 54, 48, -26, 58, 60, -18, -32),
        (4.00, -8, 3, -2, 5, 7, 6, -3, 6, 10, 24, 5),
        (4.28, -6, 2, -1, 8, 9, 9, -6, 8, 10, 27, 9),
        (5.30, -5, 0, 0, 5, 6, 8, -4, 6, 9, 4, 2)]),
    "Meteoros": (5.55, (2.25, 2.79, 3.33, 3.87), [
        (.32, 6, -8, 3, 31, 55, 22, -19, 36, 59, -11, -18),
        (.75, 1, -11, 2, 63, 53, 41, -29, 74, 52, -22, -34),
        (1.42, 8, -4, -3, 104, 33, 67, -38, 97, 30, 12, -56),
        (2.10, 6, -5, -2, 112, 35, 73, -41, 105, 20, 17, -54),
        (2.25, -7, 7, 3, 58, 13, 39, -41, 74, 12, 31, 25),
        (2.60, 2, -7, -3, 67, 34, 50, -31, 98, 30, 11, 43),
        (2.79, -6, -10, -3, 59, 18, 42, -31, 61, 15, 25, 4),
        (3.14, 2, 9, 2, 88, 26, 54, -38, 76, 28, 12, -32),
        (3.33, -8, 12, 4, 57, 14, 34, -48, 69, 24, 23, 1),
        (3.68, 5, -3, -1, 71, 47, 56, -26, 89, 49, -6, 26),
        (3.87, -10, 1, 0, 28, 15, 22, -20, 36, 18, 34, -15),
        (4.23, -8, 0, 1, 15, 13, 12, -9, 15, 12, 25, 3),
        (4.80, -4, 0, 0, 9, 9, 9, -8, 7, 9, 12, 7)]),
    "Transicion": (1.8, (), [
        (.55, 9, -6, 0, 38, 73, 24, -33, 40, 75, -21, -43),
        (.95, 8, -4, 0, 40, 75, 25, -35, 44, 75, -23, -46),
        (1.16, -6, 8, 3, 28, 28, 35, -20, 50, 16, 24, 38),
        (1.44, -3, 4, -2, 17, 22, 23, -10, 30, 12, 14, 20)]),
}


def rotate(matrix, vector):
    return sum((axis * value for axis, value in zip(matrix, vector)), O)


def inverse(matrix):
    return tuple(V(*row) for row in zip(*matrix))


def multiply(a, b):
    return tuple(rotate(a, column) for column in b)


def pose(parent, name, rotation, position=O):
    obj = item(parent, "Pose", name)
    frame(obj, "CFrame", position, rotation)
    xml(obj[0], "float", 1, name="Weight")
    return obj


def articulate(key, values, delay, lead):
    pitch, yaw, roll, arm, elbow, tilt, side, left, bend, wings, halo = values
    base = degrees(pitch, yaw, roll)
    torso = pose(pose(key, "HumanoidRootPart", degrees()), "Torso", base)
    head = pose(torso, "Head", degrees(-pitch * .55, lead[1] * .55 - yaw, -roll * .65))
    pose(head, "HairBack", degrees(-delay[0] * .7, -delay[1] * .42))
    pose(torso, "Halo", degrees(rz=halo))
    for sign, suffix in ((-1, "R"), (1, "L")):
        hip = V(1.02 * sign, -1.7, 0)
        pose(torso, "Leg" + suffix, inverse(base), rotate(inverse(base), hip) - hip)
        wing_angle = wings if sign < 0 else delay[9]
        pose(torso, "WingRoot" + suffix, degrees(wing_angle * .24, -sign * wing_angle * .52, sign * wing_angle))
        pose(head, "HairLateral" + suffix, degrees(-delay[0] * .52, 0, -delay[2] * .8 + delay[9] * sign * .2))
        shoulder = degrees(arm if sign < 0 else left, 0, sign * abs(wings) * .72)
        lower = degrees(elbow if sign < 0 else bend)
        upper = pose(torso, "UpperArm" + suffix, shoulder)
        fore = pose(upper, "Forearm" + suffix, lower)
        if sign < 0:
            chain = multiply(base, multiply(shoulder, lower))
            pose(fore, "FistR", multiply(inverse(chain), degrees(tilt, 0, side)))
        else:
            pose(fore, "FistL", degrees(-bend * .25))


def build():
    tree = root()
    folder = item(tree, "Folder", "AtaquesBossReloj")
    for name, (duration, hits, poses) in MOVES.items():
        sequence = item(folder, "KeyframeSequence", name)
        xml(sequence[0], "bool", "false", name="Loop")
        xml(sequence[0], "token", 2, name="Priority")
        points = [(0, *REST), *poses, (duration - .12, *REST)]

        def sample(t):
            for a, b in zip(points, points[1:]):
                if a[0] <= t <= b[0]:
                    u = (t - a[0]) / (b[0] - a[0])
                    eased = u * u * (3 - 2 * u)
                    return tuple(x + (y - x) * eased for x, y in zip(a[1:], b[1:]))
            return REST

        times = {point[0] for point in points} | {duration}
        for a, b in zip(points, points[1:]):
            steps = max(4, math.ceil((b[0] - a[0]) * 12))
            times.update(round(a[0] + (b[0] - a[0]) * i / steps, 4) for i in range(1, steps))
        assert set(hits) <= times
        for t in sorted(times):
            label = "Impacto" + str(hits.index(t) + 1) if t in hits else "Pose"
            key = item(sequence, "Keyframe", label)
            xml(key[0], "float", t, name="Time")
            articulate(key, sample(t), sample(t - .09), sample(t + .10) if t > 0 else REST)
    write_xml(Path(__file__).resolve().parents[1] / "art/Bosses/BossReloj/AtaquesBossReloj.rbxmx", tree)


if __name__ == "__main__":
    build()
