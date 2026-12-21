"""Añade la pose de reposo de Vetto al paquete existente de la galería.

Ejecutar con Blender en segundo plano y después con Python 3.14 --merge.
"""
import sys
import struct
import zlib
import base64
import xml.etree.ElementTree as ET
from pathlib import Path

root = Path(__file__).resolve().parents[1]
gallery = root / "art/Galeria/GaleriaModelos.rbxmx"
fragment = root / "art/Personajes/Vetto/VettoGaleria.tmp"


def item(parent, cls, name, value=None):
    node = ET.SubElement(parent, "Item", {"class": cls})
    props = ET.SubElement(node, "Properties")
    ET.SubElement(props, "string", name="Name").text = name
    if value is not None:
        ET.SubElement(props, "int64" if cls == "IntValue" else "string", name="Value").text = str(value)
    return node


def compressed(parent, name, data):
    encoded = base64.b64encode(zlib.compress(data, 9)).decode()
    chunks = [encoded[i:i+90000] for i in range(0, len(encoded), 90000)]
    for i, chunk in enumerate(chunks):
        item(parent, "StringValue", name+"_"+str(i), chunk)
    item(parent, "IntValue", name+"Count", len(chunks))


if "--merge" in sys.argv:
    from compression import zstd
    tree = ET.parse(gallery)
    parent = tree.getroot().find("Item")
    assert parent.find("./Properties/string[@name='Name']").text == "GaleriaModelos"
    old = next((n for n in parent.findall("Item") if n.find("./Properties/string[@name='Name']").text == "Vetto"), None)
    if old is not None:
        parent.remove(old)
    folder = ET.parse(fragment).getroot()
    groups = {}
    for node in folder.findall("Item"):
        if node.get("class") == "StringValue":
            name = node.find("./Properties/string[@name='Name']").text
            prefix, idx = name.rsplit("_", 1)
            groups.setdefault(prefix, []).append((int(idx), node))
    for prefix, nodes in groups.items():
        raw = "".join(n.find("./Properties/string[@name='Value']").text for _, n in sorted(nodes))
        data = zstd.compress(zlib.decompress(base64.b64decode(raw)), level=12)
        encoded = base64.b64encode(data).decode()
        chunks = [encoded[i:i+90000] for i in range(0, len(encoded), 90000)]
        count = next(n for n in folder.findall("Item") if n.find("./Properties/string[@name='Name']").text == prefix+"Count")
        count.find("./Properties/int64[@name='Value']").text = str(len(chunks))
        for _, n in nodes:
            folder.remove(n)
        for i, chunk in enumerate(chunks):
            item(folder, "StringValue", prefix+"_"+str(i), chunk)
    parent.append(folder)
    for i, n in enumerate(tree.iter("Item")):
        n.set("referent", "RBX"+str(i))
    tree.write(gallery, encoding="utf-8")
else:
    import bpy
    import numpy as np
    bpy.ops.wm.open_mainfile(filepath=str(root/"art/Personajes/Vetto/Fase3/Vetto_Fase3.blend"))
    rig = bpy.data.objects["Vetto"]
    rig.animation_data.action = None
    bpy.context.scene.frame_set(1)
    objects = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    mats = list(dict.fromkeys(m for o in objects for m in o.data.materials))
    assert len(mats) <= 64
    atlas = np.zeros((1024,1024,4), dtype=np.uint8)
    atlas[:,:,3] = 255
    for i,m in enumerate(mats):
        bs = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        rgb = np.array(bs.inputs["Base Color"].default_value[:3])
        rgb = np.where(rgb <= .0031308, rgb*12.92, 1.055*rgb**(1/2.4)-.055)
        x,y = i%8*128, i//8*128
        atlas[y:y+128,x:x+128,:3] = np.round(np.clip(rgb,0,1)*255).astype(np.uint8)
    graph = bpy.context.evaluated_depsgraph_get()
    triangles = []
    for obj in objects:
        ob = obj.evaluated_get(graph)
        ob.data.calc_loop_triangles()
        for tri in ob.data.loop_triangles:
            i = next(i for i,m in enumerate(mats) if m.name == ob.data.materials[tri.material_index].name)
            # EditableImage recibe filas desde arriba. La galería usa esas mismas
            # coordenadas de imagen para las UV de EditableMesh.
            uv = ((i%8+.5)/8, (i//8+.5)/8)
            corners = []
            for vi in tri.vertices:
                v = ob.matrix_world @ ob.data.vertices[vi].co
                corners.append((v.x,v.z,-v.y,*uv))
            triangles.append(corners)
    assert len(triangles) == 15750
    points = np.array([v[:3] for t in triangles for v in t])
    lo, hi = points.min(axis=0), points.max(axis=0)
    center = (lo+hi)/2
    scale = 12/(hi[1]-lo[1])
    folder = ET.Element("Item", {"class":"Folder"})
    props = ET.SubElement(folder,"Properties")
    ET.SubElement(props,"string",name="Name").text = "Vetto"
    compressed(folder,"Atlas",atlas.tobytes())
    count = 0
    for start in range(0,len(triangles),6000):
        vertices, indices = {}, []
        for tri in triangles[start:start+6000]:
            for x,y,z,u,v in tri:
                p = ((x-center[0])*scale,(y-lo[1])*scale,(z-center[2])*scale)
                key = struct.pack("<5f",*p,u,v)
                indices.append(vertices.setdefault(key,len(vertices)))
        data = struct.pack("<II",len(vertices),len(indices))+b"".join(vertices)
        data += struct.pack("<"+"I"*len(indices),*indices)
        compressed(folder,"Mesh"+str(count),data)
        count += 1
    item(folder,"IntValue","MeshCount",count)
    ET.ElementTree(folder).write(fragment,encoding="utf-8")
    print("Vetto preparado",len(triangles),count,flush=True)
