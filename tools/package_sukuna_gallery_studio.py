"""Prepara un modelo importable de la galería para Studio."""
import xml.etree.ElementTree as ET
from pathlib import Path

root = Path(__file__).resolve().parents[1]
gallery = ET.parse(root / "art/Galeria/GaleriaModelos.rbxmx").getroot()
statue = next(n for n in gallery.findall("./Item/Item") if n.find("./Properties/string").text == "Sukuna")
statue.find("./Properties/string").text = "Sukuna"
mallas = (root / "src/server/Maps/Galeria/GaleriaMallas.luau").read_text(encoding="utf-8")
mallas = mallas.replace('local config = require(ReplicatedStorage.Shared.Configs.GaleriaConfig)', '')
mallas = mallas.replace('local source = ReplicatedStorage:WaitForChild("GaleriaModelos")', 'local source = script.Parent.Modelos')
mallas = mallas.replace('config.Center', 'Vector3.new(-120, 0, 0)')
room = (root / "src/server/Maps/Galeria/Galeria.luau").read_text(encoding="utf-8")
room = room.replace('local config = require(ReplicatedStorage.Shared.Configs.GaleriaConfig)', 'local config = { Center = Vector3.new(-120, 0, 0), Characters = {{ Id = "Sukuna", Name = "Sukuna" }} }')
room = room.replace('local Mallas = require(script.Parent.GaleriaMallas)', '')
source = '--!strict\nlocal Mallas = (function()\n' + mallas + '\nend)()\nlocal Galeria = (function()\n' + room + '\nend)()\nGaleria.Build(workspace, Vector3.zero, workspace)\n'
out = ET.Element("roblox", version="4")
folder = ET.SubElement(out, "Item", {"class": "Folder"})
props = ET.SubElement(folder, "Properties")
ET.SubElement(props, "string", name="Name").text = "GaleriaSukunaV2"
models = ET.SubElement(folder, "Item", {"class": "Folder"})
ET.SubElement(ET.SubElement(models, "Properties"), "string", name="Name").text = "Modelos"
models.append(statue)
script = ET.SubElement(folder, "Item", {"class": "Script"})
props = ET.SubElement(script, "Properties")
ET.SubElement(props, "string", name="Name").text = "ConstruirGaleria"
ET.SubElement(props, "ProtectedString", name="Source").text = source
for i, node in enumerate(out.iter("Item")):
    node.set("referent", "RBX" + str(i))
ET.ElementTree(out).write(root / "art/Bosses/Sukuna/V2/GaleriaSukunaV2.rbxmx", encoding="utf-8")
