"""Pruebas locales del Frente 1. Requieren luau y luau-compile en PATH."""
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import audit_character as audit

MODULES = {
    "Config": "src/shared/Configs/ZabuzaConfig.luau",
    "Attack": "src/server/Enemies/Zabuza/ZabuzaAttack.luau",
    "Primitives": "src/client/Controllers/VFX/VFXPrimitives.luau",
    "Router": "src/client/Controllers/VFX/Enemies/EnemyAttackVFX.luau",
}
SERVICE = "src/server/EnemyService.luau"


class ContractTests(unittest.TestCase):
    def test_luau(self):
        subprocess.run(["luau-compile", "--null", *MODULES.values(), SERVICE], cwd=ROOT, check=True)
        suite = Path(__file__).with_name("ZabuzaContracts.luau").read_text(encoding="utf8")
        for key, path in MODULES.items():
            source = (ROOT / path).read_text(encoding="utf-8-sig")
            suite = suite.replace(f"-- @module {key}", f"local {key} = (function()\n{source}\nend)()")
        with tempfile.TemporaryDirectory() as tmp:
            runner = Path(tmp) / "contracts.luau"
            runner.write_text(suite, encoding="utf8")
            subprocess.run(["luau", str(runner)], check=True, timeout=20)

    def test_wiring(self):
        service = (ROOT / SERVICE).read_text(encoding="utf8")
        self.assertIn("ZabuzaAttack.ResolveArenaBounds(arenaBounds)", service)
        self.assertIn("variant, model, path)", service)
        self.assertIn("event, model, path)", service)
        self.assertIn('"WaterDragonImpact" else "WaterDragonCancel"', service)
        self.assertIn("ZabuzaAttack.FireWaterDragon(model, root, humanoid, path, bounds", service)
        self.assertIn("PlayEnemyAttack = EnemyAttackVFX.Play", (
            ROOT / "src/client/Controllers/VFXController.luau").read_text(encoding="utf8"))

    def test_inventory(self):
        result = audit.audit("Zabuza")
        self.assertEqual(result["errors"], [])
        self.assertEqual(result["segments"], 6)
        self.assertEqual(result["rig"]["samples"]["WaterDragon"], 43)
        self.assertIn("Zabuza", audit.OWNED_ROSTER)

    def test_bad_hit_frame(self):
        # Datos sintéticos fuera del repo. La prueba no certifica marcadores artísticos.
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            (folder / "Motion").mkdir()
            (folder / "R15").mkdir()
            source = ROOT / "art/Bosses/Zabuza/R15/ZabuzaR15MeshData.rbxmx"
            (folder / "R15" / source.name).write_bytes(source.read_bytes())
            data = {"character": "Zabuza", "fps": 30, "clips": {
                "WaterDragon": {"category": "Attack", "frames": 43, "looped": False,
                                "durationSeconds": 1.4, "events": [{"name": "HitFrame", "frame": 26}]}}}
            manifest = folder / "Motion/MotionManifest.json"
            config = (ROOT / MODULES["Config"]).read_text(encoding="utf8")
            for frame in (26, 27):
                data["clips"]["WaterDragon"]["events"][0]["frame"] = frame
                manifest.write_text(json.dumps(data), encoding="utf8")
                report = {"errors": [], "pending": []}
                audit.check_motion(folder, "Zabuza", config, report)
                self.assertEqual(any("HitFrame" in err for err in report["errors"]), frame != 27)


if __name__ == "__main__":
    unittest.main()
