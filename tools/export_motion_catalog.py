"""Exporta tools/motion_library_catalog.json desde la fuente viva tools/miniboss_base_motion.py.

Ejecutar vía Blender (porque miniboss_base_motion.py importa mathutils):
  blender --background --factory-startup --python-exit-code 1 \
    --python tools/export_motion_catalog.py
"""
from __future__ import annotations

import json
import sys
from pathlib import Path
from typing import Dict, List, Tuple

ROOT = Path(__file__).resolve().parents[1]
TOOLS_DIR = Path(__file__).resolve().parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

from miniboss_base_motion import (  # noqa: E402
    AGILE_MALE_CLIP_SPECS,
    ALL_CLIP_SPECS,
    ARCHETYPE_PROFILES,
    CLIP_SPECS,
    FEMALE_CLIP_SPECS,
    FPS,
    POSE_FIELDS,
    _build_agile_male_cycles,
    _build_female_cycles,
)

OUT_JSON = TOOLS_DIR / "motion_library_catalog.json"


def _vec_list_to_compact_dicts(keys: List[Tuple[float, List[float]]]) -> List[dict]:
    result = []
    for frame, vec in keys:
        pose = {k: round(float(v), 4) for k, v in zip(POSE_FIELDS, vec)}
        result.append({"frame": int(frame), "pose": pose})
    return result


def main() -> None:
    female_cycles = _build_female_cycles(ARCHETYPE_PROFILES["female_graceful"])
    agile_cycles = _build_agile_male_cycles(ARCHETYPE_PROFILES["shinobi_agile"])

    group_map: Dict[str, tuple[str, str, str]] = {}
    for s in CLIP_SPECS:
        group_map[s.name] = ("base_13", "beast_brawler", "Vetto")
    for s in FEMALE_CLIP_SPECS:
        group_map[s.name] = ("female_exclusive", "female_graceful", "Fana")
    for s in AGILE_MALE_CLIP_SPECS:
        group_map[s.name] = ("agile_male_ninja", "shinobi_agile", "Madara")

    raw_keyframes = {
        "Walk_Female": _vec_list_to_compact_dicts(female_cycles["Walk_Female"]),
        "Run_Female": _vec_list_to_compact_dicts(female_cycles["Run_Female"]),
        "Walk_Agile": _vec_list_to_compact_dicts(agile_cycles["Walk_Agile"]),
        "Run_Ninja": _vec_list_to_compact_dicts(agile_cycles["Run_Ninja"]),
    }

    clips_dict = {}
    for spec in ALL_CLIP_SPECS:
        grp, prof, ref_char = group_map[spec.name]
        entry = {
            "category": spec.category,
            "group": grp,
            "priority": spec.priority,
            "frames": spec.frames + 1,
            "intervals": spec.frames,
            "durationSeconds": round(spec.frames / FPS, 4),
            "looped": spec.looped,
            "events": [{"frame": fr, "name": ev} for fr, ev in spec.events],
            "sampleFrame": spec.sample_frame,
            "description": spec.description,
            "recommendedProfile": prof,
            "referenceCharacter": ref_char,
            "fileName": f"{spec.name}.fbx",
        }
        if spec.name in raw_keyframes:
            entry["keyframes"] = raw_keyframes[spec.name]
        clips_dict[spec.name] = entry

    profiles_dict = {
        name: {
            "speedScale": p.speed_scale,
            "leanBias": p.lean_bias,
            "crouchBias": p.crouch_bias,
            "armSpread": p.arm_spread,
            "aggression": p.aggression,
            "guardAsym": p.guard_asym,
        }
        for name, p in ARCHETYPE_PROFILES.items()
    }

    catalog = {
        "schemaVersion": "1.0",
        "title": "SalvandoDimensiones — Catálogo Compartido de Movimientos Base",
        "fps": FPS,
        "totalClips": len(ALL_CLIP_SPECS),
        "sourceModule": "tools/miniboss_base_motion.py",
        "applicatorScript": "tools/apply_motion_to_character.py",
        "luauConfig": "src/shared/Configs/MinibossBaseMotionConfig.luau",
        "docsGuide": "docs/Biblioteca_Movimientos_Base.md",
        "presets": {
            "female": {
                "clips": [s.name for s in FEMALE_CLIP_SPECS],
                "defaultProfile": "female_graceful",
                "description": "Caminata y carrera exclusivas para personajes femeninos (estilo Fana).",
            },
            "agile_male": {
                "clips": [s.name for s in AGILE_MALE_CLIP_SPECS],
                "defaultProfile": "shinobi_agile",
                "description": "Caminata erguida ligera y carrera ninja estilo Naruto para varones no pesados (estilo Madara).",
            },
            "ninja": {
                "clips": [s.name for s in AGILE_MALE_CLIP_SPECS],
                "defaultProfile": "shinobi_agile",
                "description": "Alias de agile_male.",
            },
            "heavy_13": {
                "clips": [s.name for s in CLIP_SPECS],
                "defaultProfile": "beast_brawler",
                "description": "Los 13 movimientos base originales para minibosses pesados (estilo Vetto).",
            },
            "all_17": {
                "clips": [s.name for s in ALL_CLIP_SPECS],
                "defaultProfile": "shinobi_agile",
                "description": "Biblioteca completa de 17 clips.",
            },
        },
        "profiles": profiles_dict,
        "rigConventions": {
            "axesBlender": {
                "forward": "-Y",
                "up": "+Z",
                "leftSide": "+X (.L)",
                "rightSide": "-X (.R)",
                "xPlus": "Inclina +Z -> -Y (hacia delante) / -Z -> +Y (atrás)",
                "yPlus": "Inclina +Z -> +X (hacia .L)",
                "zPlus": "Gira -Y -> +X (hacia la izquierda)",
            },
            "supportedRigs": {
                "humanoid_17": {
                    "examples": ["Fana", "Madara"],
                    "rootBone": "Root",
                    "remap": {"Pelvis": "Root", "Torso": "Spine", "Tabard": "Mantle"},
                    "translationScale": "rig_height / 10.0",
                },
                "miniboss_22": {
                    "examples": ["Vetto"],
                    "rootBone": "Pelvis",
                    "remap": {},
                    "translationScale": "1.0",
                },
            },
            "poseFields": list(POSE_FIELDS),
        },
        "referenceAssets": {
            "showcaseVideo": "art/Gallery/MotionReferences/Showcase_NuevosMovimientos.mp4",
            "fana": {
                "sourceBlend": "art/Bosses/Fana/Fana.blend",
                "manifest": "art/Bosses/Fana/MovimientosFemeninos/MotionManifest.json",
                "blockingLateral": "art/Bosses/Fana/MovimientosFemeninos/Previews/Paso2_Blocking_Lateral.png",
                "blocking3Cuartos": "art/Bosses/Fana/MovimientosFemeninos/Previews/Paso2_Blocking_3Cuartos.png",
                "fbxDir": "art/Bosses/Fana/MovimientosFemeninos/Animaciones",
            },
            "madara": {
                "sourceBlend": "art/Bosses/Madara/Madara.blend",
                "manifest": "art/Bosses/Madara/MovimientosAgiles/MotionManifest.json",
                "blockingLateral": "art/Bosses/Madara/MovimientosAgiles/Previews/Paso2_Madara_Blocking_Lateral.png",
                "blocking3Cuartos": "art/Bosses/Madara/MovimientosAgiles/Previews/Paso2_Madara_Blocking_3Cuartos.png",
                "fbxDir": "art/Bosses/Madara/MovimientosAgiles/Animaciones",
            },
            "vetto": {
                "sourceBlend": "art/Bosses/Vetto/Vetto.blend",
                "manifest": "art/Bosses/Vetto/MovimientosBase/MotionManifest.json",
                "fbxDir": "art/Bosses/Vetto/MovimientosBase/Animaciones",
            },
        },
        "quickCommands": {
            "applyFemale": '& "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup --python-exit-code 1 --python tools/apply_motion_to_character.py -- --blend art/Bosses/<Nombre>/<Nombre>.blend --out-dir art/Bosses/<Nombre>/MovimientosFemeninos --preset female --export-fbx',
            "applyAgileMale": '& "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup --python-exit-code 1 --python tools/apply_motion_to_character.py -- --blend art/Bosses/<Nombre>/<Nombre>.blend --out-dir art/Bosses/<Nombre>/MovimientosAgiles --preset agile_male --smooth-secondary --export-fbx',
            "applySingleClip": '& "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup --python-exit-code 1 --python tools/apply_motion_to_character.py -- --blend art/Bosses/<Nombre>/<Nombre>.blend --out-dir art/Bosses/<Nombre>/Movimientos --clips Run_Ninja --profile shinobi_agile --export-fbx',
        },
        "clips": clips_dict,
    }

    OUT_JSON.write_text(json.dumps(catalog, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"CATALOG OK: {OUT_JSON} ({len(ALL_CLIP_SPECS)} clips, {OUT_JSON.stat().st_size} bytes)", flush=True)


if __name__ == "__main__":
    main()
