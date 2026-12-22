"""Produce los clips editables de BossReloj. Ejecutar desde la raíz con Python."""
from pathlib import Path
import math

from build_boss_reloj import O, V, frame, item, root, write_xml, xml
from build_boss_reloj_idle import degrees


# Tiempo, torso XYZ, brazo/codo derechos, ángulo del báculo X/Z,
# brazo/codo izquierdos, apertura de las alas y giro del halo.
REST = (0,) * 11
MOVES = {
    "Meteoros": (5.55, (2.25, 2.79, 3.33, 3.87), [
        (.32, 9, -8, 3, 31, 55, 22, -19, 36, 59, -19, -18),
        (.75, 1, -11, 2, 63, 53, 41, -29, 84, 42, 19, -34),
        (1.42, 8, -4, -3, 104, 33, 67, -38, 97, 30, 12, -56),
        (2.10, 6, -5, -2, 112, 35, 73, -41, 105, 20, 17, -54),
        (2.25, -7, 7, 3, 58, 13, 39, -41, 74, 12, 31, 25),
        (2.60, 2, -7, -3, 67, 34, 50, -31, 98, 30, 11, 43),
        (2.79, -6, -10, -3, 59, 18, 42, -31, 61, 15, 25, 4),
        (3.14, 2, 9, 2, 88, 26, 54, -38, 76, 28, 12, -32),
        (3.33, -8, 12, 4, 57, 14, 34, -48, 69, 24, 23, 1),
        (3.68, 5, -3, -1, 71, 47, 56, -26, 89, 49, -6, 26),
        (3.87, -10, 1, 0, 28, 15, 22, -20, 36, 18, 10, -15),
        (4.23, -8, 0, 1, 15, 13, 12, -9, 15, 12, -12, 3),
        (4.80, -4, 0, 0, 9, 9, 9, -8, 7, 9, 12, 7)]),
    "TajoVacio": (2.22, (1.26,), [
        (.45, 6, 0, 0, 26, 52, 32, -48, 16, 22, -14, -10),
        (.70, 6, 0, 0, 32, 54, 35, -57, 20, 29, -24, -18),
        (1.12, 3, 0, 0, 32, 54, 35, -57, 22, 29, 24, -25),
        (1.26, -7, 0, 0, 26, 48, 28, -54, 25, 20, 142, 27),
        (1.34, -8, 0, 0, 24, 45, 25, -51, 24, 17, 137, 32),
        (1.40, -6, 0, 0, 22, 41, 23, -47, 21, 15, 105, 26),
        (1.60, -3, 0, 0, 18, 33, 20, -37, 16, 13, -15, 14),
        (1.87, -1, 0, 0, 8, 14, 9, -15, 6, 8, 4, 5)]),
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


def articulate(key, values, delay, lead, name):
    pitch, yaw, roll, arm, elbow, tilt, side, left, bend, wings, halo = values
    base = degrees(pitch, yaw, roll)
    torso = pose(pose(key, "HumanoidRootPart", degrees()), "Torso", base)
    head = pose(torso, "Head", degrees(-pitch * .55, lead[1] * .55 - yaw, -roll * .65))
    pose(head, "HairBack", degrees(-delay[0] * .7, -delay[1] * .42))
    pose(torso, "Halo", degrees(rz=halo))
    for sign, suffix in ((-1, "R"), (1, "L")):
        hip = V(1.02 * sign, -1.7, 0)
        pose(torso, "Leg" + suffix, inverse(base), rotate(inverse(base), hip) - hip)
        if name == "TajoVacio":
            crossed = max(0, wings) / 142
            pose(torso, "WingRoot" + suffix, degrees(0, sign * wings, 0),
                 V(0, sign * .4 * crossed, -.65 * crossed))
        else:
            wing_angle = wings if sign < 0 else delay[9]
            pose(torso, "WingRoot" + suffix, degrees(wing_angle * .24, -sign * wing_angle * .52, sign * wing_angle))
        pose(head, "HairLateral" + suffix, degrees(-delay[0] * .52, 0, -delay[2] * .8 + delay[9] * sign * .2))
        flare = 10 if name == "TajoVacio" else abs(wings) * .72
        shoulder = degrees(arm if sign < 0 else left, 0, sign * flare)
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
            articulate(key, sample(t), sample(t - .09), sample(t + .10) if t > 0 else REST, name)
    write_xml(Path(__file__).resolve().parents[1] / "art/Bosses/BossReloj/AtaquesBossReloj.rbxmx", tree)


if __name__ == "__main__":
    build()
