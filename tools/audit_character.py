"""Auditoría local de personajes. No publica recursos ni modifica el manifest."""
from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
import re
import subprocess
import sys
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
# Cada entrada vincula el momento de contacto o lanzamiento con la config del servidor.
OWNED_ROSTER = {
    "Zabuza": {
        "HeavySpinSlash": ("SlashHitTime", "SlamHitTime"),
        "SilentKill": ("SilentSlashTime",),
        "WaterPrison": ("WaterPrisonGrabTime",),
        "WaterDragon": ("WaterDragonLaunchTime",),
    },
    "Kimimaro": {
        "WillowDance": ("Hit1Time", "Hit2Time", "Hit3Time", "Hit4Time"),
        "CamelliaDance": ("CamelliaThrustTime", "CamelliaCrescentTime"),
        "TenFingerBullets": ("TenFingerVolley1Time", "TenFingerVolley2Time", "TenFingerVolley3Time"),
        "BrackenDance": ("BrackenWave1Time",),
    },
}
MARKERS = {"Anticipation", "HitStart", "HitFrame", "HitEnd", "Recovery", "VfxCue", "SfxCue"}
LOCOMOTION = ("Walk_Agile", "Run_Ninja")


def number(source, key):
    match = re.search(rf"^\s*{key}\s*=\s*([\d.]+)(?:\s*/\s*([\d.]+))?\s*,", source, re.M)
    if not match or not float(match[2] or 1):
        raise ValueError(f"Falta un valor numérico válido para {key}")
    return float(match[1]) / float(match[2] or 1)


def read_rig(path, names):
    fields = {item.findtext("Properties/string[@name='Name']"):
              item.findtext("Properties/string[@name='Value']")
              for item in ET.parse(path).iter("Item") if item.get("class") == "StringValue"}
    parts = json.loads(fields["Parts"])
    if not parts or len(set(parts)) != len(parts):
        raise ValueError("Lista de piezas R15 vacía o duplicada")
    samples = {}
    for name in names:
        rows = json.loads(fields[name])
        if not rows or any(len(row) != len(parts) or any(
                len(pose) != 7 or not all(math.isfinite(x) for x in pose) for pose in row
        ) for row in rows):
            raise ValueError(f"Poses R15 inválidas en {name}")
        samples[name] = len(rows)
    return {"parts": len(parts), "samples": samples}


def check_motion(folder, name, config, report):
    attacks = OWNED_ROSTER[name]
    rig = read_rig(folder / "R15" / f"{name}R15MeshData.rbxmx", [*LOCOMOTION, *attacks])
    report["rig"] = rig
    motion = folder / "Motion"
    data = json.loads((motion / "MotionManifest.json").read_text(encoding="utf-8-sig"))
    if data["character"] != name:
        raise ValueError("El manifest corresponde a otro personaje")
    report["sourceRig"] = {k: data.get(k) for k in ("rigName", "bones", "height")}
    if data.get("height") is not None and not (0 < data["height"] < math.inf):
        report["errors"].append("Altura del rig inválida")
    clips = data["clips"]
    for key, count in rig["samples"].items():
        attack = key in attacks
        filename = f"{name}_{key}" if attack else key
        clip = clips.get(key, clips.get(filename))
        if not clip:
            report["pending" if attack else "errors"].append(f"Falta {key} en MotionManifest.json")
            clip = {}
        file = (motion / clip.get("file", f"Animaciones/{filename}.fbx")).resolve()
        if not file.is_relative_to(folder.resolve()):
            report["errors"].append(f"Ruta de clip ajena a {name} en {key}")
        elif not file.is_file() or not file.stat().st_size:
            report["pending"].append(f"FBX local ausente o vacío en {key}")
        if not clip:
            continue
        fps = clip.get("fps", data.get("fps"))
        frames = clip["frames"]
        first = clip.get("startFrame", 0 if attack else 1)
        if not isinstance(frames, int) or frames <= 0 or not (0 < fps < math.inf):
            raise ValueError(f"FPS o duración inválidos en {key}")
        if clip["looped"] is not (not attack) or clip["category"] not in (
                ("Attack", "Ultimate") if attack else ("Locomotion",)):
            report["errors"].append(f"Categoría o bucle incorrecto en {key}")
        # Al empaquetar un bucle se elimina la última muestra idéntica a la primera.
        if frames != count + int(not attack) or not math.isclose(
                clip["durationSeconds"], (frames - 1) / fps, abs_tol=0.001):
            report["errors"].append(f"Duración o muestras incompatibles en {key} ({count} en R15)")
        events = clip.get("events", [])
        for event in events:
            if not isinstance(event["frame"], int) or not first <= event["frame"] < first + frames:
                report["errors"].append(f"Marcador fuera de rango en {key} ({event['name']})")
        if not attack:
            continue
        if name == "Kimimaro":
            check_kimimaro_clip(key, clip, config, fps, first, report)
        missing = MARKERS.difference(e["name"] for e in events)
        if missing:
            report["pending"].append(f"{key} sin {', '.join(sorted(missing))}")
        hits = [e["frame"] - first for e in events if e["name"] == "HitFrame"]
        expected = [number(config, field) * fps for field in attacks[key]]
        if hits and (len(hits) != len(expected) or any(
                abs(a - b) > 0.01 for a, b in zip(sorted(hits), expected))):
            report["errors"].append(f"{key} HitFrame {hits}, servidor {expected} a {fps} FPS")
        if clip.get("verified") is not True:
            report["pending"].append(f"{key} requiere evidencia de marcadores verificados")


# Cada par vincula un marcador del clip con un instante de la configuración.
KIMIMARO_EVENTS = {
    "WillowDance": {
        "BoneEmerge": "BoneEmergeTime", "PrepEnd": "PrepEndTime", "Hit1Thrust": "Hit1Time",
        "Hit2CrossSlash": "Hit2Time", "Hit3SpinStrike": "Hit3Time", "Hit4FullSpin": "Hit4Time",
        "VulnerableStart": "VulnerableStartTime", "Release": "WillowReleaseTime", "ComboEnd": "AnimationDuration",
    },
    "CamelliaDance": {
        "SwordPullStart": "CamelliaSwordPullTime", "SwordDrawn": "CamelliaSwordDrawnTime",
        "ThrustHit": "CamelliaThrustTime", "CrescentWindup": "CamelliaCrescentWindupTime",
        "CrescentHit": "CamelliaCrescentTime", "VulnerableStart": "CamelliaVulnerableStartTime",
        "Release": "CamelliaReleaseTime", "ComboEnd": "CamelliaDuration",
    },
    "TenFingerBullets": {
        "ChargeStart": "TenFingerChargeStartTime", "VulnerableStart": "TenFingerVulnerableStartTime",
        "Release": "TenFingerReleaseTime", "ComboEnd": "TenFingerDuration",
        **{f"Volley{i}Lock": f"TenFingerVolley{i}LockTime" for i in range(1, 4)},
        **{f"Volley{i}Fire": f"TenFingerVolley{i}Time" for i in range(1, 4)},
    },
    "BrackenDance": {
        "FlameIgnite": "BrackenFlameIgniteTime", "PalmSlam": "BrackenPalmSlamTime",
        "CracksExpand": "BrackenCracksExpandTime", "StandUpStart": "BrackenStandUpTime",
        "VulnerableStart": "BrackenVulnerableStartTime", "ForestShatter": "BrackenShatterTime",
        "Release": "BrackenReleaseTime", "ComboEnd": "BrackenDanceDuration",
        **{f"Wave{i}Erupt": f"BrackenWave{i}Time" for i in range(1, 4)},
    },
}


def check_kimimaro_clip(key, clip, config, fps, first, report):
    if fps != 30 or first != 0:
        report["errors"].append(f"{key} requiere 30 FPS desde F0")
    fields = KIMIMARO_EVENTS[key]
    expected = {event: [number(config, field) * fps] for event, field in fields.items()}
    hits = [number(config, field) * fps for field in OWNED_ROSTER["Kimimaro"][key]]
    for marker in ("HitStart", "HitFrame", "HitEnd"):
        expected[marker] = hits
    anticipation = {"WillowDance": "PrepEnd", "CamelliaDance": "SwordDrawn",
                    "TenFingerBullets": "Volley1Lock", "BrackenDance": "FlameIgnite"}
    expected["Anticipation"] = expected[anticipation[key]]
    expected["Recovery"] = hits[-1:]
    expected["VfxCue"] = expected["SfxCue"] = expected[next(iter(fields))]
    for marker, frames in expected.items():
        actual = [e["frame"] for e in clip["events"] if e["name"] == marker]
        if actual != [round(f, 6) for f in frames]:
            report["errors"].append(f"{key}.{marker} {actual}, configuración {frames} a {fps} FPS")
    if key == "BrackenDance":
        waves = clip.get("targetWaves", {})
        if waves.get("clock") != "realSecondsAfterPalm":
            report["errors"].append("Reloj incorrecto de oleadas dirigidas")
        for field, cfg in (("count", "BrackenTargetWaves"), ("firstDelaySeconds", "BrackenFirstTargetDelay"),
                           ("intervalSeconds", "BrackenTargetWaveInterval"), ("telegraphSeconds", "BrackenTargetTelegraphTime"),
                           ("maxHitsPerPlayer", "BrackenMaxHitsPerPlayer")):
            if waves.get(field) != number(config, cfg):
                report["errors"].append(f"BrackenDance.targetWaves.{field} difiere de {cfg}")
    speed_key = "TenFingerSpeed" if key == "TenFingerBullets" else f"{key}Speed"
    speed = number(config, speed_key)
    mult = number(config, "Phase2AttackSpeedMult")
    if speed <= 0 or mult <= 0 or speed * mult > 3 or speed < 0.25:
        raise ValueError(f"Velocidad fuera de rango en {key}")
    report.setdefault("hitSeconds", {})[key] = {
        phase: [round(frame / fps / rate, 4) for frame in hits]
        for phase, rate in (("phase1", speed), ("phase2", speed * mult))
    }


def check_kimimaro_resources(folder, config, report):
    report["assets"] = {}
    for section, keys in (
        ("WillowDanceTextures", ("SlashArc", "PierceStar", "RadialBurst", "BoneShard")),
        ("TenFinger", ("Charge", "Volley1", "Volley2", "Volley3")),
        ("Bracken", ("FlameIgnite", "PalmSlam", "WaveErupt", "ZoneErupt", "Shatter")),
    ):
        block = re.search(rf"\b{section}\s*=\s*{{([^}}]*)}}", config)
        if not block:
            raise ValueError(f"Falta {section}")
        ids = dict(re.findall(r'(\w+)\s*=\s*"([^"]*)"', block[1]))
        for key in keys:
            if section == "WillowDanceTextures":
                uri = ids[key]
                slug = re.sub(r"([A-Z])", r"_\1", key).lower()
                path = folder / "VFX/Textures" / f"willow{slug}.png"
            else:
                uri = ids["Custom" + key]
                path = folder / "Audio" / f"Kimimaro_{section}_{key}.wav"
            local = path.is_file() and path.stat().st_size > 0
            if not local:
                report["pending"].append(f"Falta el recurso local {path.name}")
            if not uri or uri.startswith("rbxasset://"):
                report["pending"].append(f"Falta vincular {path.name}")
            elif not re.fullmatch(r"rbxassetid://[1-9]\d*", uri):
                report["errors"].append(f"ID inválido en {section}.{key}")
            report["assets"][path.name] = {"local": local, "uri": uri, "universeAccess": "unverified"}


def check_resources(folder, name, config, report):
    if name == "Kimimaro":
        if number(config, "Phase2HealthThreshold") != 0.5:
            report["errors"].append("Phase2HealthThreshold debe ser 50 %")
        return check_kimimaro_resources(folder, config, report)
    xml = ET.parse(folder / "VFX" / f"{name}WaterDragonAsset.rbxmx")
    segments = {item.findtext("Properties/string[@name='Name']"): item
                for item in xml.iter("Item") if item.get("class") == "MeshPart"}
    refs = dict(re.findall(r'Name\s*=\s*"(\w+)"[^\n]*?MeshId\s*=\s*"([^"]+)"', config))
    if len(segments) != 6 or refs.keys() != segments.keys():
        report["errors"].append("Los seis segmentos no coinciden con la configuración")
    for part, item in segments.items():
        mesh = item.findtext("Properties/Content[@name='MeshId']/url")
        size = item.find("Properties/Vector3[@name='InitialSize']")
        if not mesh or refs.get(part) != mesh or size is None or any(
                float(size.findtext(axis, "0")) <= 0 for axis in "XYZ"):
            report["errors"].append(f"MeshId o InitialSize inválido en {part}")
    report["segments"] = len(segments)
    report["scale"] = number(config, "WaterDragonScale")
    if report["scale"] <= 0:
        report["errors"].append("Escala del dragón inválida")
    report["assets"] = {}
    for section, keys in (("Sounds", ("Charge", "Surge", "Impact")),
                          ("Textures", ("Mist", "Splash", "Stream", "WaveRing"))):
        block = re.search(rf"WaterDragon{section}\s*=\s*{{([^}}]*)}}", config)
        if not block:
            raise ValueError(f"Falta WaterDragon{section}")
        ids = dict(re.findall(r'(\w+)\s*=\s*"([^"]*)"', block[1]))
        for key in keys:
            texture = "wave_ring" if key == "WaveRing" else key.lower()
            file = (folder / "Audio" / f"{name}_WaterDragon_{key}.wav" if section == "Sounds"
                    else folder / "VFX" / "Textures" / f"water_{texture}.png")
            local = file.is_file() and file.stat().st_size > 0
            uri = ids[key]
            if not local:
                report["pending"].append(f"Falta el recurso local {file.name}")
            if not uri or uri.startswith("rbxasset://"):
                report["pending"].append(f"{key} usa recurso nativo o ID vacío")
            elif not re.fullmatch(r"rbxassetid://[1-9]\d*", uri):
                report["errors"].append(f"ID inválido en {key}")
            report["assets"][key] = {"local": local, "uri": uri, "universeAccess": "unverified"}


def audit(name, root=ROOT):
    folder = root / "art/Bosses" / name
    src = root / "src"
    vfx = src / "client/Controllers/VFX"
    cfg = src / "shared/Configs" / f"{name}Config.luau"
    client = vfx / "Enemies" / f"{name}VFX.luau"
    server = src / "server/Enemies" / name
    report = {"character": name, "errors": [], "pending": [], "build": None}
    paths = [cfg, client, server / f"{name}Attack.luau", server / f"{name}Builder.luau",
             src / "client/Enemies" / name / f"{name}Motion.client.luau",
             src / "shared/Definitions/Enemies/MiniBosses" / f"Naruto_{name}_MiniBoss.luau",
             vfx / "VFXPrimitives.luau", vfx / "Enemies/EnemyAttackVFX.luau", src / "server/EnemyService.luau"]
    if name == "Kimimaro":
        paths.extend([src / "shared/ArenaMath.luau", vfx / "Enemies/KimimaroVFXShapes.luau",
                      src / "client/Enemies/Kimimaro/KimimaroMusic.client.luau"])
    sources = {}
    for file in paths:
        if not file.is_file():
            report["errors"].append(f"Falta {file.relative_to(root)}")
            continue
        source = file.read_text(encoding="utf-8-sig")
        if not source.startswith("--!strict\n"):
            report["errors"].append(f"Sin --!strict en {file.relative_to(root)}")
        sources[file] = re.sub(r"--[^\n]*", "", source)
    config = sources.get(cfg, "")
    if f'Model = "{name}"' not in config or f"{name}Config" not in sources.get(paths[2], ""):
        report["errors"].append("Configuración del modelo o ataque sin vincular")
    visual = sources.get(client, "")
    if name == "Kimimaro":
        attack = sources.get(paths[2], "")
        service = sources.get(src / "server/EnemyService.luau", "")
        for key, fields in OWNED_ROSTER[name].items():
            for field in (*fields, KIMIMARO_EVENTS[key]["Release"]):
                if f"config.{field}" not in attack:
                    report["errors"].append(f"{key} sin {field} en servidor")
            for marker, field in KIMIMARO_EVENTS[key].items():
                if marker not in ("Release", "ComboEnd") and f"config.{field}" not in visual:
                    report["errors"].append(f"{key} sin {field} en VFX")
            if f"KimimaroAttack.Execute{key}" not in service:
                report["errors"].append(f"EnemyService no ejecuta {key}")
        for token in ("KimimaroAttack.ResolveArenaBounds(arenaBounds)", "KimimaroConfig.Phase2HealthThreshold",
                      "KimimaroConfig.Phase2AttackSpeedMult", "kimimaroPendingPhase2Bracken = true"):
            if token not in service:
                report["errors"].append(f"Falta {token} en EnemyService")
    elif "VFXPrimitives" not in visual or "EndPosition" not in visual:
        report["pending"].append(f"{name}VFX aún no consume las primitivas o EndPosition")
    for check in (check_motion, check_resources):
        try:
            check(folder, name, config, report)
        except (OSError, ValueError, KeyError, TypeError, AttributeError, ET.ParseError) as exc:
            report["errors"].append(f"{check.__name__} — {exc}")
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--character", choices=OWNED_ROSTER, required=True)
    parser.add_argument("--skip-build", action="store_true", help="Solo comprobaciones estáticas")
    parser.add_argument("--json", action="store_true", help="Informe JSON por stdout")
    args = parser.parse_args()
    report = audit(args.character)
    if not args.skip_build:
        build = subprocess.run([sys.executable, "build_rbxlx.py"], cwd=ROOT, stdout=sys.stderr)
        report["build"] = build.returncode
        if build.returncode:
            report["errors"].append(f"Build fallido ({build.returncode})")
    if args.json:
        print(json.dumps(report, ensure_ascii=True, indent=2))
    else:
        print(f"{args.character} | R15 {report.get('rig')} | build {report['build']}")
        for field, label in (("errors", "ERROR"), ("pending", "PENDIENTE")):
            for message in report[field]:
                print(label, message)
        print(f"{len(report['errors'])} errores, {len(report['pending'])} pendientes. Acceso y combate en Studio sin verificar.")
    return int(bool(report["errors"]))


if __name__ == "__main__":
    sys.exit(main())
