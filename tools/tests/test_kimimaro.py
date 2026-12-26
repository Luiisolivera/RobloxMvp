"""Contratos de Kimimaro. Requiere luau y luau-compile en PATH."""
import json
import re
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import audit_character as audit

MODULES = {
    "Arena": "src/shared/ArenaMath.luau",
    "Config": "src/shared/Configs/KimimaroConfig.luau",
    "Attack": "src/server/Enemies/Kimimaro/KimimaroAttack.luau",
    "Router": "src/client/Controllers/VFX/Enemies/EnemyAttackVFX.luau",
}
CONFIG = (ROOT / MODULES["Config"]).read_text(encoding="utf-8-sig")
FOLDER = ROOT / "art/Bosses/Kimimaro"


class ContractTests(unittest.TestCase):
    def test_luau(self):
        files = [*MODULES.values(), "src/server/EnemyService.luau",
                 "src/server/Enemies/Kimimaro/KimimaroBuilder.luau",
                 "src/client/Controllers/VFX/Enemies/KimimaroVFX.luau",
                 "src/client/Controllers/VFX/Enemies/KimimaroVFXShapes.luau",
                 "src/client/Enemies/Kimimaro/KimimaroMotion.client.luau",
                 "src/client/Enemies/Kimimaro/KimimaroMusic.client.luau"]
        subprocess.run(["luau-compile", "--null", *files], cwd=ROOT, check=True)
        suite = Path(__file__).with_name("KimimaroContracts.luau").read_text(encoding="utf8")
        for key, path in MODULES.items():
            source = (ROOT / path).read_text(encoding="utf-8-sig")
            suite = suite.replace(f"-- @module {key}", f"local {key} = (function()\n{source}\nend)()")
        with tempfile.TemporaryDirectory() as tmp:
            runner = Path(tmp) / "contracts.luau"
            runner.write_text(suite, encoding="utf8")
            subprocess.run(["luau", str(runner)], check=True, timeout=20)

    def test_inventory(self):
        result = audit.audit("Kimimaro")
        self.assertEqual(result["errors"], [])
        self.assertEqual(len(result["assets"]), 13)
        self.assertEqual(result["rig"]["parts"], 15)
        self.assertEqual(result["rig"]["samples"], dict(Walk_Agile=40, Run_Ninja=24, WillowDance=82,
                                                       CamelliaDance=97, TenFingerBullets=109, BrackenDance=151))
        self.assertEqual(result["hitSeconds"]["BrackenDance"]["phase1"], [1.2])
        self.assertEqual(result["hitSeconds"]["BrackenDance"]["phase2"], [1.0714])

    def test_bad_markers(self):
        clips = json.loads((FOLDER / "Motion/MotionManifest.json").read_text(encoding="utf8"))["clips"]
        for key, marker in (("WillowDance", "HitFrame"), ("CamelliaDance", "ThrustHit"),
                            ("TenFingerBullets", "Volley3Lock"), ("BrackenDance", "ForestShatter")):
            with self.subTest(key=key, marker=marker):
                clip = clips["Kimimaro_" + key]
                next(e for e in clip["events"] if e["name"] == marker)["frame"] += 1
                report = {"errors": []}
                audit.check_kimimaro_clip(key, clip, CONFIG, 30, 0, report)
                self.assertTrue(any(marker in err for err in report["errors"]))

    def test_bad_phase_and_asset(self):
        report = {"errors": [], "pending": []}
        bad = CONFIG.replace("Phase2HealthThreshold = 0.50", "Phase2HealthThreshold = 0.45")
        bad = re.sub(r'CustomCharge = "[^"]*"', 'CustomCharge = "invalid"', bad)
        audit.check_resources(FOLDER, "Kimimaro", bad, report)
        self.assertTrue(any("Phase2HealthThreshold" in e for e in report["errors"]))
        self.assertTrue(any("TenFinger.Charge" in e for e in report["errors"]))

    def test_wiring(self):
        self.assertIn('Id = "Naruto_Kimimaro_MiniBoss"', CONFIG)
        service = (ROOT / "src/server/EnemyService.luau").read_text(encoding="utf8")
        for token in ('send("TenFingerLock"', 'send("BrackenTargetZone"', 'event, model, nil, data)',
                      'model:SetAttribute("KimimaroPhase2", true)', 'KimimaroConfig.Phase2CooldownMult',
                      'KimimaroConfig.Phase2WalkSpeedMult', 'KimimaroConfig.Phase2AttackSpeedMult'):
            self.assertIn(token, service)
        visual = (ROOT / "src/client/Controllers/VFX/Enemies/KimimaroVFX.luau").read_text(encoding="utf8")
        for token in ("cast.Distances", "cast.Bounds.FloorY", "cast.Speed", "cast.StartTime",
                      "config.BrackenShatterTime", "arena.Inside(bounds, pos)"):
            self.assertIn(token, visual)


if __name__ == "__main__":
    unittest.main()
