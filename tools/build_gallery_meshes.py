"""Ejecutar con Blender en segundo plano para generar los modelos de la galería."""
import bpy
import numpy as np
import struct
import json
import zlib
import base64
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "art/Galeria"
OUT.mkdir(parents=True, exist_ok=True)

def compressed_item(folder, name, data):
    encoded = base64.b64encode(zlib.compress(data, 9)).decode()
    chunks = [encoded[i:i+90000] for i in range(0, len(encoded), 90000)]
    for i, chunk in enumerate(chunks):
        item = ET.SubElement(folder, "Item", {"class": "StringValue"})
        props = ET.SubElement(item, "Properties")
        ET.SubElement(props, "string", name="Name").text = name + "_" + str(i)
        ET.SubElement(props, "string", name="Value").text = chunk
    item = ET.SubElement(folder, "Item", {"class": "IntValue"})
    props = ET.SubElement(item, "Properties")
    ET.SubElement(props, "string", name="Name").text = name + "Count"
    ET.SubElement(props, "int64", name="Value").text = str(len(chunks))

def srgb(v):
    v = np.clip(v, 0, 1)
    return np.where(v <= .0031308, v*12.92, 1.055*v**(1/2.4)-.055)

def build(name, path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(path))
    for o in bpy.context.scene.objects:
        if o.type == "ARMATURE":
            o.data.pose_position = "REST"
    bpy.context.view_layer.update()
    graph = bpy.context.evaluated_depsgraph_get()
    objects = [o for o in bpy.context.scene.objects if o.type == "MESH" and len(o.data.materials) and len(o.data.polygons)]
    materials = list(dict.fromkeys(m for o in objects for m in o.data.materials if m))
    grid = 8
    while grid * grid < len(materials):
        grid *= 2
    tile_size = 1024 // grid
    assert tile_size >= 16
    span = tile_size - 4
    atlas = np.zeros((1024, 1024, 4), dtype=np.uint8)
    atlas[:, :, 3] = 255
    for i, m in enumerate(materials):
        bs = next((n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None) if m.use_nodes else None
        color = np.array(bs.inputs["Base Color"].default_value[:3] if bs else m.diffuse_color[:3])
        tex = next((n.image for n in m.node_tree.nodes if n.type == "TEX_IMAGE" and n.image), None) if m.use_nodes else None
        if tex and tex.size[0] and tex.size[1]:
            w, h = tex.size
            pixels = np.empty(w*h*4, dtype=np.float32)
            tex.pixels.foreach_get(pixels)
            pixels = pixels.reshape(h, w, 4)
            # Dos píxeles de margen para evitar sangrado entre materiales.
            ys = np.clip((np.arange(tile_size)-2)*h/span, 0, h-1).astype(int)
            xs = np.clip((np.arange(tile_size)-2)*w/span, 0, w-1).astype(int)
            tile = srgb(pixels[ys[:,None], xs[None,:], :3])
        else:
            tile = np.broadcast_to(srgb(color), (tile_size,tile_size,3))
        x, y = (i%grid)*tile_size, (i//grid)*tile_size
        atlas[y:y+tile_size, x:x+tile_size, :3] = np.round(tile[::-1]*255).astype(np.uint8)
    triangles = []
    for o in objects:
        ev = o.evaluated_get(graph)
        me = ev.data
        me.calc_loop_triangles()
        uv = me.uv_layers.active
        for tri in me.loop_triangles:
            mat = me.materials[tri.material_index]
            mi = next(i for i, original in enumerate(materials) if original.name == mat.name)
            corners = []
            for li in tri.loops:
                v = ev.matrix_world @ me.vertices[me.loops[li].vertex_index].co
                u, t = uv.data[li].uv if uv else (0, 0)
                corners.append((v.x, v.z, -v.y, float(u), float(t), mi))
            triangles.append(corners)
    allp = np.array([v[:3] for tri in triangles for v in tri])
    lo, hi = allp.min(axis=0), allp.max(axis=0)
    center = (lo+hi)/2
    scale = 12/(hi[1]-lo[1])
    folder = ET.Element("Item", {"class": "Folder"})
    props = ET.SubElement(folder, "Properties")
    ET.SubElement(props, "string", name="Name").text = name
    compressed_item(folder, "Atlas", atlas.tobytes())
    count = 0
    for start in range(0, len(triangles), 6000):
        vertices, indices = {}, []
        for tri in triangles[start:start+6000]:
            for x,y,z,u,v,mi in tri:
                p = ((x-center[0])*scale, (y-lo[1])*scale, (z-center[2])*scale)
                # GLTF UV tiene origen superior, Blender inferior.
                uv = ((mi%grid*tile_size+2+np.clip(u,0,1)*span)/1024,
                      (mi//grid*tile_size+2+(1-np.clip(v,0,1))*span)/1024)
                key = struct.pack("<5f", *p, *uv)
                indices.append(vertices.setdefault(key, len(vertices)))
        blob = struct.pack("<II",len(vertices),len(indices)) + b"".join(vertices)
        blob += struct.pack("<"+"I"*len(indices),*indices)
        compressed_item(folder, "Mesh"+str(count), blob)
        count += 1
    item = ET.SubElement(folder, "Item", {"class": "IntValue"})
    props = ET.SubElement(item, "Properties")
    ET.SubElement(props, "string", name="Name").text = "MeshCount"
    ET.SubElement(props, "int64", name="Value").text = str(count)
    print(name, len(triangles), count, flush=True)
    return folder

root = ET.Element("roblox", version="4")
gallery = ET.SubElement(root, "Item", {"class": "Folder"})
props = ET.SubElement(gallery, "Properties")
ET.SubElement(props, "string", name="Name").text = "GaleriaModelos"
for name, path in [
    ("DemonioBlanco", ROOT/"art/Personajes/DemonioBlanco/DemonioBlanco.glb"),
]:
    gallery.append(build(name, path))
ET.ElementTree(root).write(OUT/"GaleriaModelos.rbxmx", encoding="utf-8")
