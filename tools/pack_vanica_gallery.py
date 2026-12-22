"""Empaqueta la pose de exhibición y las estelas. Python 3.14 y Blender 5.3."""
import base64
import os
import struct
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path

BASE = Path(__file__).resolve().parents[1] / "art/Bosses/Vanica"


def extract(tmp):
    import bpy
    import numpy as np

    scene = bpy.context.scene
    scene.frame_set(1)
    graph = bpy.context.evaluated_depsgraph_get()
    collection = next(c for c in scene.collection.children if c.name.startswith("01 "))
    triangles = []
    for obj in collection.all_objects:
        if obj.type != "MESH":
            continue
        current = obj.evaluated_get(graph)
        mesh = current.data
        uvs = mesh.uv_layers.active.data
        for face in mesh.loop_triangles:
            tri = []
            for index in face.loops:
                pos = current.matrix_world @ mesh.vertices[mesh.loops[index].vertex_index].co
                u, v = uvs[index].uv
                tri.append((pos.x, pos.z, -pos.y, u, 1 - v))
            triangles.append(tri)
            # Los brillos de pelo y joyas son láminas visibles desde ambos lados.
            if len(mesh.polygons) == 1:
                triangles.append(tri[::-1])
    data = np.array(triangles, dtype="<f4")
    lo, hi = data[:, :, :3].min((0, 1)), data[:, :, :3].max((0, 1))
    data[:, :, :3] -= [(hi[0] + lo[0])/2, lo[1], (hi[2] + lo[2])/2]
    data[:, :, :3] *= 9 / (hi[1] - lo[1])
    assert np.isfinite(data).all() and len(data) > 0
    print("Bounds", lo, hi, "triangles", len(data))
    data.tofile(tmp / "triangles")

    def sample(name, width, height):
        image = bpy.data.images[name]
        w, h = image.size
        rgba = np.empty(w*h*4, np.float32)
        image.pixels.foreach_get(rgba)
        linear = rgba.reshape(height, h//height, width, w//width, 4).mean((1, 3))
        return np.where(linear < .0031308, linear*12.92, 1.055*linear**(1/2.4)-.055).clip(0, 1)

    def save(name, rgba):
        np.rint(rgba * 255).astype(np.uint8).tofile(tmp / name)

    atlas = sample("Vanica_Color", 1024, 1024)[::-1].copy()
    atlas[:, :, 3] = 1
    save("Atlas", atlas)
    # El eje ascendente de Blender recorre el eje U de los Beams.
    light = sample("Veil | Violet flow", 128, 768).transpose(1, 0, 2).copy()
    shadow = sample("Veil | Umbral core", 128, 768).transpose(1, 0, 2).copy()
    light[:, :, 3] = light[:, :, 2] ** 1.15
    light[:, :, :3] /= np.maximum(.012, light[:, :, 2:3])
    shadow[:, :, 3] = shadow[:, :, 0]
    shadow[:, :, :3] = (0.038, .012, .069)
    save("Flow", light.clip(0, 1))
    save("Shadow", shadow)


def pack(tmp):
    from compression import zstd

    previous = BASE / "VanicaMeshData.rbxmx"
    sheet_items = []
    if previous.exists():
        old_folder = ET.parse(previous).getroot().find("Item")
        sheet_items = [
            child for child in old_folder.findall("Item")
            if child.find("./Properties/string[@name='Name']").text.startswith("AuraSheet")
        ]
    doc = ET.Element("roblox", version="4")
    def item(parent, kind, name, value=None):
        obj = ET.SubElement(parent, "Item", {"class": kind, "referent": f"RBXVANICA{len(list(doc.iter('Item')))}"})
        props = ET.SubElement(obj, "Properties")
        ET.SubElement(props, "string", name="Name").text = name
        if value is not None:
            ET.SubElement(props, "string" if kind == "StringValue" else "int64", name="Value").text = str(value)
        return obj

    folder = item(doc, "Folder", "Vanica")
    def encode(key, data):
        payload = base64.b64encode(zstd.compress(data, level=14)).decode("ascii")
        assert zstd.decompress(base64.b64decode(payload)) == data
        chunks = [payload[i:i+88000] for i in range(0, len(payload), 88000)]
        for i, chunk in enumerate(chunks):
            item(folder, "StringValue", f"{key}_{i}", chunk)
        item(folder, "IntValue", key+"Count", len(chunks))

    for name, pixels in (("Atlas", 1024**2), ("Flow", 768*128), ("Shadow", 768*128)):
        raw = (tmp / name).read_bytes()
        assert len(raw) == 4*pixels
        encode(name, raw)
    raw = (tmp / "triangles").read_bytes()
    stride = 60*5400
    for batch, start in enumerate(range(0, len(raw), stride)):
        block = raw[start:start+stride]
        vertices = {}
        indices = [vertices.setdefault(block[i:i+20], len(vertices)) for i in range(0, len(block), 20)]
        assert len(indices) % 3 == 0 and len(vertices) < 60000
        encode(f"Mesh{batch}", struct.pack("<II",len(vertices),len(indices)) + b"".join(vertices)
               + struct.pack(f"<{len(indices)}I", *indices))
    item(folder, "IntValue", "MeshCount", batch+1)
    folder.extend(sheet_items)
    ET.ElementTree(doc).write(BASE / "VanicaMeshData.rbxmx", encoding="utf-8")


if __name__ == "__main__":
    if "--" in sys.argv:
        extract(Path(sys.argv[-1]))
    else:
        with tempfile.TemporaryDirectory() as work:
            blender = os.getenv("BLENDER_EXE", "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe")
            subprocess.run([blender, "-b", "--factory-startup", str(BASE / "Vanica_R6.blend"),
                            "--python-exit-code", "1", "-P", __file__, "--", work], check=True)
            pack(Path(work))

