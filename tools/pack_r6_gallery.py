"""Empaqueta la pose visible de un .blend R6 con un único atlas de 1024 px. Python 3.14."""
import base64
import os
import struct
import subprocess
import sys
import tempfile
from pathlib import Path
import xml.etree.ElementTree as ET


def extract(work, parts=None, *, byte_srgb=False):
    import bpy
    import numpy as np

    scene = bpy.context.scene
    graph = bpy.context.evaluated_depsgraph_get()
    images = set()
    triangles = []
    ranges = []
    for o in scene.objects:
        if o.type != "MESH" or o.hide_render:
            continue
        current = o.evaluated_get(graph)
        me = current.data
        ranges.append((o, len(triangles), len(triangles)+len(me.loop_triangles)))
        images.update(n.image for m in me.materials for n in m.node_tree.nodes if n.type=="TEX_IMAGE")
        for tri in me.loop_triangles:
            row = []
            for loop in tri.loops:
                p = current.matrix_world @ me.vertices[me.loops[loop].vertex_index].co
                u,v = me.uv_layers.active.data[loop].uv
                row.append((p.x,p.z,-p.y,u,1-v))
            triangles.append(row)
    image, = images
    assert tuple(image.size)==(1024,1024)
    rgba = np.empty(1024*1024*4,dtype=np.float32)
    image.pixels.foreach_get(rgba)
    rgba = rgba.reshape(1024,1024,4)[::-1]
    # Los atlas PNG en bytes ya se leen en sRGB. Conservar la ruta histórica de los atlas lineales.
    if not byte_srgb:
        rgba = np.where(rgba<.0031308,rgba*12.92,1.055*rgba**(1/2.4)-.055)
    np.rint(rgba.clip(0,1)*255).astype(np.uint8).tofile(work/"atlas")
    data = np.asarray(triangles,dtype="<f4")
    assert np.isfinite(data).all() and (data[:,:,3:]>=0).all() and (data[:,:,3:]<=1).all()
    pos = data[:,:,:3]
    lo,hi = pos.min((0,1)),pos.max((0,1))
    center = np.array([(hi[0]+lo[0])/2,lo[1],(hi[2]+lo[2])/2])
    scale = 9/(hi[1]-lo[1])
    pos -= center
    pos *= scale
    area = np.linalg.norm(np.cross(pos[:,1]-pos[:,0],pos[:,2]-pos[:,0]),axis=1)
    data[area>1e-8].tofile(work/"triangles")
    if parts is not None:
        for obj, first, end in ranges:
            parts.append((obj, int((area[first:end]>1e-8).sum())))
        return center, float(scale)
    print("Gallery",len(data),int((area>1e-8).sum()),"triangles")


def package(work,path, batches=None, metadata=None):
    from compression import zstd
    doc = ET.Element("roblox",version="4")
    def item(parent,kind,key,value=None):
        ref = "RBX"+path.stem.upper()+str(len(list(doc.iter("Item"))))
        obj = ET.SubElement(parent,"Item",{"class":kind,"referent":ref})
        props = ET.SubElement(obj,"Properties")
        ET.SubElement(props,"string",name="Name").text = key
        if value is not None:
            ET.SubElement(props,"int64" if kind=="IntValue" else "string",name="Value").text = str(value)
        return obj
    folder = item(doc,"Folder",path.stem)
    def encode(key,raw):
        encoded = base64.b64encode(zstd.compress(raw,level=14)).decode("ascii")
        assert zstd.decompress(base64.b64decode(encoded))==raw
        chunks = [encoded[i:i+88000] for i in range(0,len(encoded),88000)]
        for i,chunk in enumerate(chunks):
            item(folder,"StringValue",f"{key}_{i}",chunk)
        item(folder,"IntValue",key+"Count",len(chunks))

    encode("Atlas",(work/"atlas").read_bytes())
    data = (work/"triangles").read_bytes()
    stride = 5400*60
    if batches is None:
        batches = [len(data[i:i+stride])//60 for i in range(0,len(data),stride)]
    assert sum(batches)*60==len(data)
    start = 0
    for batch,count in enumerate(batches):
        raw = data[start:start+count*60]
        start += count*60
        points = {}
        indices = [points.setdefault(raw[i:i+20],len(points)) for i in range(0,len(raw),20)]
        assert len(indices)%3==0 and len(points)<60000
        assert all(len(set(indices[i:i+3]))==3 for i in range(0,len(indices),3))
        encode(f"Mesh{batch}",struct.pack("<II",len(points),len(indices))+b"".join(points)
               +struct.pack(f"<{len(indices)}I",*indices))
    item(folder,"IntValue","MeshCount",batch+1)
    for key,value in (metadata or {}).items():
        assert len(value)<88000
        item(folder,"StringValue",key,value)
    dest = path.with_name(path.stem+"MeshData.rbxmx")
    ET.ElementTree(doc).write(dest,encoding="utf-8")
    print(dest,batch+1,"meshes",dest.stat().st_size,"bytes")


if __name__=="__main__":
    if "--" in sys.argv:
        extract(Path(sys.argv[-1]))
    else:
        path = Path(sys.argv[1]).resolve(strict=True)
        blender = os.getenv("BLENDER_EXE","C:/Program Files/Blender Foundation/Blender 5.3/blender.exe")
        with tempfile.TemporaryDirectory() as tmp:
            subprocess.run([blender,"-b","--factory-startup",str(path),"--python-exit-code","1",
                            "-P",__file__,"--",tmp],check=True)
            package(Path(tmp),path)

