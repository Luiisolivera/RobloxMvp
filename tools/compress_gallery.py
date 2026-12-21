"""Convierte el paquete de Blender a Zstandard para EncodingService. Python 3.14+."""
import base64
from compression import zstd
from pathlib import Path
import xml.etree.ElementTree as ET
import zlib

path = Path(__file__).resolve().parents[1] / "art/Galeria/GaleriaModelos.rbxmx"
tree = ET.parse(path)
for folder in tree.getroot().findall("./Item/Item"):
    groups = {}
    for item in list(folder.findall("Item")):
        if item.get("class") != "StringValue":
            continue
        name = item.find("./Properties/string[@name='Name']").text
        prefix, index = name.rsplit("_", 1)
        groups.setdefault(prefix, []).append((int(index), item))
    for prefix, items in groups.items():
        items.sort()
        encoded = "".join(item.find("./Properties/string[@name='Value']").text or "" for _, item in items)
        data = zstd.compress(zlib.decompress(base64.b64decode(encoded)), level=12)
        encoded = base64.b64encode(data).decode()
        chunks = [encoded[i:i+90000] for i in range(0, len(encoded), 90000)]
        count = next(item for item in folder.findall("Item")
                     if item.get("class") == "IntValue"
                     and item.find("./Properties/string[@name='Name']").text == prefix + "Count")
        count.find("./Properties/int64[@name='Value']").text = str(len(chunks))
        for _, item in items:
            folder.remove(item)
        for i, chunk in enumerate(chunks):
            item = ET.SubElement(folder, "Item", {"class": "StringValue"})
            props = ET.SubElement(item, "Properties")
            ET.SubElement(props, "string", name="Name").text = prefix + "_" + str(i)
            ET.SubElement(props, "string", name="Value").text = chunk
for i, item in enumerate(tree.iter("Item")):
    item.set("referent", "RBX" + str(i))
tree.write(path, encoding="utf-8")

# Sukuna comparte el atlas completo con el jefe y evita la reducción por material.
from pack_sukuna_v2 import package
package()
