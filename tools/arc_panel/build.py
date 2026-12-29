"""Crea un lugar de prueba independiente con los módulos reales del arco."""
from pathlib import Path
import xml.etree.ElementTree as ET

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
SRC = ROOT / "src"
place = ET.Element("roblox", version="4")


def item(parent, cls, name, path=None):
    node = ET.SubElement(parent, "Item", {"class": cls})
    props = ET.SubElement(node, "Properties")
    ET.SubElement(props, "string", name="Name").text = name
    if path:
        ET.SubElement(props, "ProtectedString", name="Source").text = path.read_text("utf-8-sig")
    return node


def modules(parent, directory):
    folder = item(parent, "Folder", directory.name)
    for path in sorted(directory.iterdir()):
        if path.is_dir():
            modules(folder, path)
        elif path.suffix == ".luau":
            item(folder, "ModuleScript", path.stem, path)


world = item(place, "Workspace", "Workspace")
ET.SubElement(world.find("Properties"), "bool", name="StreamingEnabled").text = "false"
storage = item(place, "ReplicatedStorage", "ReplicatedStorage")
shared = item(storage, "Folder", "Shared")
for name in ["Types", "MovementConfig"]:
    item(shared, "ModuleScript", name, SRC / "shared" / (name + ".luau"))
server = item(place, "ServerScriptService", "ServerScriptService")
modules(server, SRC / "server/Maps")
item(server, "Script", "PanelServer", HERE / "Panel.server.luau")
client = item(item(place, "StarterPlayer", "StarterPlayer"), "StarterPlayerScripts", "StarterPlayerScripts")
for name in ["CameraController", "InputController", "PlayerMovement", "ArcSight", "MapAmbientController", "ZabuzaAtmosphereController"]:
    item(client, "ModuleScript", name, SRC / "client/Controllers" / (name + ".luau"))
item(client, "LocalScript", "PanelClient", HERE / "Panel.client.luau")
out = ROOT / "SalvandoDimensiones_Panel.rbxlx"
ET.ElementTree(place).write(out, encoding="utf-8")
ET.parse(out)
print(out)
