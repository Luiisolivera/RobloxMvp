"""Build the native Roblox idle clip and an isolated place for playing it."""

from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
import xml.etree.ElementTree as ET

from build_boss_reloj import O, V, frame, generate, item, root, toward, write_xml, xml

REPOSITORY = Path(__file__).resolve().parents[1]
PERIOD = 12
SAMPLE_RATE = 4


def degrees(rx=0, ry=0, rz=0):
    """Columns of Rx * Ry * Rz, as stored by a Roblox CoordinateFrame."""
    cx, cy, cz = (math.cos(math.radians(angle)) for angle in (rx, ry, rz))
    sx, sy, sz = (math.sin(math.radians(angle)) for angle in (rx, ry, rz))
    return (
        V(cy * cz, cx * sz + sx * sy * cz, sx * sz - cx * sy * cz),
        V(-cy * sz, cx * cz - sx * sy * sz, sx * cz + cx * sy * sz),
        V(sy, -sx * cy, cx * cy),
    )


def poses_at(t):
    phase = math.tau * t / PERIOD
    lift = math.sin(phase * 2)
    trailing_l = math.sin(phase * 2 - .34) + math.sin(.34)
    trailing_r = math.sin(phase * 2 - .74) + math.sin(.74)
    trailing_back = math.sin(phase * 2 - 1.36) + math.sin(1.36)
    turn = 360 * t / PERIOD
    return {
        "WingRootL": degrees(1.35 * lift, -2.05 * lift, 2.55 * lift),
        "WingRootR": degrees(1.35 * lift, 2.05 * lift, -2.55 * lift),
        "HairLateralL": degrees(1.12 * trailing_l, 0, .72 * trailing_l),
        "HairLateralR": degrees(1.12 * trailing_r, 0, -.72 * trailing_r),
        "HairBack": degrees(1.34 * trailing_back, .67 * trailing_back),
        "SateliteL": degrees(rz=turn),
        "SateliteR": degrees(rz=-turn),
        "RuedaMayorL": degrees(rz=-turn),
        "RuedaMayorR": degrees(rz=turn),
        "RuedaBajaL": degrees(rz=turn * 2),
        "RuedaBajaR": degrees(rz=-turn * 2),
    }


def clip():
    package = root()
    sequence = item(package, "KeyframeSequence", "ReposoBossReloj")
    xml(sequence[0], "bool", "true", name="Loop")
    xml(sequence[0], "token", 0, name="Priority")  # Enum.AnimationPriority.Idle

    def pose(parent, name, motions):
        bone = item(parent, "Pose", name)
        frame(bone, "CFrame", O, motions.get(name, degrees()))
        xml(bone[0], "token", 0, name="EasingStyle")  # Linear
        xml(bone[0], "float", 1, name="Weight")
        return bone

    for sample in range(PERIOD * SAMPLE_RATE + 1):
        t = sample / SAMPLE_RATE
        key = item(sequence, "Keyframe", "Inicio" if t == 0 else "Fin" if t == PERIOD else "Keyframe")
        xml(key[0], "float", t, name="Time")
        # The terminal pose is an exact repeat; adjacent gear steps remain below 180°.
        motion = poses_at(0 if t == PERIOD else t)
        root_pose = pose(key, "HumanoidRootPart", motion)
        torso = pose(root_pose, "Torso", motion)
        head = pose(torso, "Head", motion)
        for name in ("HairLateralL", "HairLateralR", "HairBack"):
            pose(head, name, motion)
        for side in ("L", "R"):
            wing = pose(torso, "WingRoot" + side, motion)
            for gear in ("RuedaMayor", "RuedaBaja"):
                pose(wing, gear + side, motion)
        halo = pose(torso, "Halo", motion)
        for side in ("L", "R"):
            pose(halo, "Satelite" + side, motion)
    return package


def named(parent, name):
    return next(node for node in parent.findall("Item") if node.findtext("Properties/string[@name='Name']") == name)


def compile_asset(scratch, name, tree, destination):
    project = scratch / (name + ".project.json")
    project.write_text(json.dumps({"name": name, "tree": tree}), encoding="utf-8")
    subprocess.run(["rojo", "build", str(project), "--output", str(destination)], check=True)


def compile_place(scratch, name, services, destination):
    tree = {"$className": "DataModel"}
    for service in services:
        kind = service.get("class")
        wrapper = root()
        wrapper.append(service)
        source = scratch / (kind + ".rbxmx")
        write_xml(source, wrapper)
        tree[kind] = {"$path": source.name}
    compile_asset(scratch, name, tree, destination)


def build(output, repack_rig):
    if repack_rig:
        generate(output, 2, "frente")

    stage = ET.parse(output / "BossReloj_Estudio.rbxlx").getroot()
    item.count = max(int(node.get("referent")[3:]) for node in stage.iter("Item"))

    sequence = clip()
    write_xml(output / "ReposoBossReloj.rbxmx", sequence)

    server = item(stage, "ServerScriptService", "ServerScriptService")
    preview = item(server, "Script", "ReproducirReposo")
    xml(preview[0], "ProtectedString",
        (REPOSITORY / "tools" / "BossRelojIdlePreview.server.luau").read_text(encoding="utf-8"),
        name="Source")
    storage = item(stage, "ServerStorage", "ServerStorage")
    storage.append(sequence[0])

    # Keep the Rojo project and its XML inputs within the workspace for sandboxed builds.
    with TemporaryDirectory(prefix=".idle-build-", dir=output) as directory:
        scratch = Path(directory).resolve()
        scene = stage.find("Item[@class='Workspace']")
        light = stage.find("Item[@class='Lighting']")
        if repack_rig:
            compile_asset(scratch, "BossReloj", {"$path": "../BossReloj.rbxmx"}, output / "BossReloj.rbxm")
            compile_place(scratch, "BossReloj_Estudio",
                          (scene, light, stage.find("Item[@class='ReplicatedStorage']")),
                          output / "BossReloj_Estudio.rbxl")

        # The animation place keeps one display copy, with its own front camera.
        camera = named(scene, "Camera")
        eye, target = V(1.1, 10.2, -63), V(1.05, 9.30, 0)
        for prop in list(camera[0]):
            if prop.get("name") in ("CFrame", "Focus"):
                camera[0].remove(prop)
        frame(camera, "CFrame", eye, toward(target, eye))
        frame(camera, "Focus", target)
        compile_asset(scratch, "ReposoBossReloj", {"$path":"../ReposoBossReloj.rbxmx"},
                      output / "ReposoBossReloj.rbxm")
        compile_place(scratch, "BossReloj_Reposo", (scene, light, server, storage),
                      output / "BossReloj_Reposo.rbxl")


def build_playtest(output):
    stage = ET.parse(output / "BossReloj_Estudio.rbxlx").getroot()
    item.count = max(int(node.get("referent")[3:]) for node in stage.iter("Item"))
    scene = stage.find("Item[@class='Workspace']")
    light = stage.find("Item[@class='Lighting']")
    # Streaming is disabled for this small inspection scene so the full silhouette is always present.
    xml(scene[0], "bool", "false", name="StreamingEnabled")
    storage = item(stage, "ReplicatedStorage", "ReplicatedStorage")
    storage.append(clip()[0])
    server = item(stage, "ServerScriptService", "ServerScriptService")
    session = item(server, "Script", "SalaDeInspeccion")
    xml(session[0], "ProtectedString", 'game:GetService("Players").CharacterAutoLoads = false',
        name="Source")
    starter = item(stage, "StarterPlayer", "StarterPlayer")
    scripts = item(starter, "StarterPlayerScripts", "StarterPlayerScripts")
    view = item(scripts, "LocalScript", "InspeccionBossReloj")
    xml(view[0], "ProtectedString",
        (REPOSITORY / "tools" / "BossRelojPlaytest.client.luau").read_text(encoding="utf-8"),
        name="Source")
    with TemporaryDirectory(prefix=".playtest-build-", dir=output) as directory:
        compile_place(Path(directory).resolve(), "BossReloj_SalaDePrueba",
                      (scene, light, storage, server, starter),
                      output / "BossReloj_SalaDePrueba.rbxl")


if __name__ == "__main__":
    arguments = argparse.ArgumentParser(description=__doc__)
    arguments.add_argument("--output", type=Path, default=REPOSITORY / "art" / "Bosses" / "BossReloj")
    arguments.add_argument("--repack-rig", action="store_true", help="Regenerate the static rig formats as well")
    arguments.add_argument("--playtest", action="store_true", help="Build the client-playable inspection place")
    options = arguments.parse_args()
    if options.playtest:
        build_playtest(options.output.resolve())
    else:
        build(options.output.resolve(), options.repack_rig)
