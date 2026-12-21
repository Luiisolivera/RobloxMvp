"""Extrae el modelo que Roblox Studio guardó en la prueba local de Jogo."""
from pathlib import Path
import xml.etree.ElementTree as ET

root = Path(__file__).resolve().parents[1]
folder = root / "art/Personajes/Jogo"
source = ET.parse(folder / "V2/Jogo_Importacion.rbxlx").getroot()
model = source.find('./Item[@class="Workspace"]/Item[@class="Model"]')
assert model is not None
name = model.find('./Properties/string[@name="Name"]')
assert name is not None and name.text == "Jogo_V2"
name.text = "JogoAsset"
assert len(list(model.iterfind('.//Item[@class="Bone"]'))) == 19
assert not any(item.get("class") in ("Script", "LocalScript", "ModuleScript")
               for item in model.iter("Item"))
refs = {item.get("referent") for item in model.iter("Item")}
assert all(ref.text in refs or ref.text == "null" for ref in model.iter("Ref"))
shared = {s.get("md5"): s for s in source.findall("./SharedStrings/SharedString")}
used = {(s.text or "").strip() for s in model.iter("SharedString")}
assert used <= shared.keys()
result = ET.Element("roblox", version="4")
result.append(model)
table = ET.SubElement(result, "SharedStrings")
for digest in sorted(used):
    table.append(shared[digest])
ET.ElementTree(result).write(folder / "JogoAsset.rbxmx", encoding="utf-8")
