"""Descarga las dependencias oficiales de Roblox y registra sus versiones."""
from pathlib import Path
import hashlib
import json
import urllib.request

ROOT = Path(__file__).resolve().parents[1]
VENDOR = ROOT / "vendor" / "roblox"
PLUGIN = ROOT / "tools" / "roblox-vfx-editor"


def fetch(url, accept="application/octet-stream"):
    request = urllib.request.Request(url, headers={
        "User-Agent": "SalvandoDimensiones-ToolSetup",
        "Accept": accept,
    })
    with urllib.request.urlopen(request, timeout=60) as response:
        return response.read()


def main():
    manifest = {}
    sources = {
        "spr": ("Fraktality/spr", "master", ["spr.lua", "LICENSE"]),
        "RbxCameraShaker": ("Sleitnick/RbxCameraShaker", "master", [
            "src/CameraShaker/init.lua",
            "src/CameraShaker/CameraShakeInstance.lua",
            "src/CameraShaker/CameraShakePresets.lua",
            "LICENSE",
        ]),
    }
    for name, (repo, branch, files) in sources.items():
        commit = json.loads(fetch(
            f"https://api.github.com/repos/{repo}/commits/{branch}",
            "application/vnd.github+json"))["sha"]
        manifest[name] = {"repository": repo, "commit": commit, "files": {}}
        for source in files:
            if source == "LICENSE":
                dest = VENDOR / "licenses" / f"{name}.txt"
            elif name == "spr":
                dest = VENDOR / "spr.lua"
            else:
                dest = VENDOR / "CameraShaker" / Path(source).name
            data = fetch(f"https://raw.githubusercontent.com/{repo}/{commit}/{source}")
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes(data)
            manifest[name]["files"][str(dest.relative_to(ROOT))] = hashlib.sha256(data).hexdigest()

    release = json.loads(fetch(
        "https://api.github.com/repos/tijnepema/vfx-editor/releases/tags/v1.0.9",
        "application/vnd.github+json"))
    asset = next(a for a in release["assets"] if a["name"] == "build.rbxm")
    data = fetch(asset["browser_download_url"])
    if not data.startswith(b"<roblox!") and not data.startswith(b"<roblox"):
        raise ValueError("El archivo recibido no tiene formato Roblox binario")
    PLUGIN.mkdir(parents=True, exist_ok=True)
    (PLUGIN / "VFXEditor.rbxm").write_bytes(data)
    (PLUGIN / "LICENSE.md").write_bytes(fetch(
        "https://raw.githubusercontent.com/tijnepema/vfx-editor/v1.0.9/LICENSE.md"))
    manifest["VFXEditor"] = {
        "repository": "tijnepema/vfx-editor", "release": "v1.0.9",
        "sha256": hashlib.sha256(data).hexdigest(),
    }
    (VENDOR / "versions.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print("Dependencias y complemento descargados.")


if __name__ == "__main__":
    main()
