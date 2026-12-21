"""Extrae los modelos *MeshData.rbxmx de la Galería a archivos .glb locales (glTF 2.0).

Lee los buffers Zstd + Base64 almacenados en:
- art/Bosses/DemonioBlanco/DemonioBlancoMeshData.rbxmx
- art/Bosses/Sukuna/SukunaMeshData.rbxmx
- art/Bosses/Madara/MadaraMeshData.rbxmx
- art/Bosses/Fana/FanaMeshData.rbxmx

Genera junto a cada uno un archivo <Nombre>.glb con textura PNG embebida
(1024x1024 RGBA) listo para importar con "Import 3D" en Roblox Studio y
guardar como <Nombre>Asset.rbxmx nativo. Los .glb están ignorados en Git.

Uso (desde la raíz del repositorio):
    python tools/extract_gallery_meshes.py
"""
from __future__ import annotations

import base64
import io
import json
import struct
import xml.etree.ElementTree as ET
from compression import zstd
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
BOSS_NAMES = ["DemonioBlanco", "Sukuna", "Madara", "Fana"]
ATLAS_SIZE = 1024


def read_folder_values(folder: ET.Element) -> tuple[dict[str, int], dict[str, str]]:
    ints: dict[str, int] = {}
    strs: dict[str, str] = {}
    for el in folder.findall("Item"):
        name_el = el.find("./Properties/string[@name='Name']")
        if name_el is None or name_el.text is None:
            continue
        name = name_el.text
        cls = el.get("class")
        if cls == "IntValue":
            val_el = el.find("./Properties/int64[@name='Value']")
            ints[name] = int(val_el.text) if val_el is not None and val_el.text else 0
        elif cls == "StringValue":
            val_el = el.find("./Properties/string[@name='Value']")
            strs[name] = val_el.text or "" if val_el is not None else ""
    return ints, strs


def decode_field(ints: dict[str, int], strs: dict[str, str], field: str) -> bytes:
    count = ints[f"{field}Count"]
    b64 = "".join(strs[f"{field}_{i}"] for i in range(count))
    return zstd.decompress(base64.b64decode(b64))


def pad4(buf: bytearray, fill: bytes = b"\x00") -> None:
    rem = len(buf) % 4
    if rem:
        buf.extend(fill * (4 - rem))


def build_glb(name: str, rbxmx_path: Path, out_path: Path) -> tuple[int, int, int]:
    root = ET.parse(rbxmx_path).getroot()
    folder = root.find("Item")
    if folder is None:
        raise ValueError(f"No se encontró <Item> raíz en {rbxmx_path}")

    ints, strs = read_folder_values(folder)
    atlas_raw = decode_field(ints, strs, "Atlas")
    expected_atlas = ATLAS_SIZE * ATLAS_SIZE * 4
    if len(atlas_raw) != expected_atlas:
        raise ValueError(
            f"Tamaño de Atlas inesperado en {name}: {len(atlas_raw)} bytes "
            f"(esperado {expected_atlas} para {ATLAS_SIZE}x{ATLAS_SIZE} RGBA)"
        )

    img = Image.frombytes("RGBA", (ATLAS_SIZE, ATLAS_SIZE), atlas_raw)
    png_io = io.BytesIO()
    img.save(png_io, format="PNG")
    png_bytes = png_io.getvalue()

    bin_buf = bytearray()
    buffer_views: list[dict] = []
    accessors: list[dict] = []
    meshes: list[dict] = []
    nodes: list[dict] = []

    def add_view(data: bytes, target: int | None = None) -> int:
        pad4(bin_buf)
        offset = len(bin_buf)
        bin_buf.extend(data)
        view: dict = {"buffer": 0, "byteOffset": offset, "byteLength": len(data)}
        if target is not None:
            view["target"] = target
        buffer_views.append(view)
        return len(buffer_views) - 1

    png_view = add_view(png_bytes)

    mesh_count = ints["MeshCount"]
    total_verts = 0
    total_tris = 0

    for batch in range(mesh_count):
        data = decode_field(ints, strs, f"Mesh{batch}")
        nv, ni = struct.unpack_from("<II", data, 0)
        expected_len = 8 + nv * 20 + ni * 4
        if len(data) != expected_len:
            raise ValueError(
                f"Buffer Mesh{batch} inesperado en {name}: {len(data)} bytes "
                f"(esperado {expected_len} para nv={nv}, ni={ni})"
            )

        pos_bytes = bytearray()
        uv_bytes = bytearray()
        min_p = [float("inf"), float("inf"), float("inf")]
        max_p = [float("-inf"), float("-inf"), float("-inf")]

        for i in range(nv):
            off = 8 + i * 20
            x, y, z, u, v = struct.unpack_from("<fffff", data, off)
            pos_bytes.extend(struct.pack("<fff", x, y, z))
            uv_bytes.extend(struct.pack("<ff", u, v))
            if x < min_p[0]:
                min_p[0] = x
            if y < min_p[1]:
                min_p[1] = y
            if z < min_p[2]:
                min_p[2] = z
            if x > max_p[0]:
                max_p[0] = x
            if y > max_p[1]:
                max_p[1] = y
            if z > max_p[2]:
                max_p[2] = z

        idx_start = 8 + nv * 20
        idx_bytes = data[idx_start : idx_start + ni * 4]

        pos_view = add_view(bytes(pos_bytes), target=34962)  # ARRAY_BUFFER
        uv_view = add_view(bytes(uv_bytes), target=34962)  # ARRAY_BUFFER
        idx_view = add_view(idx_bytes, target=34963)  # ELEMENT_ARRAY_BUFFER

        pos_acc = len(accessors)
        accessors.append(
            {
                "bufferView": pos_view,
                "componentType": 5126,  # FLOAT
                "count": nv,
                "type": "VEC3",
                "min": min_p,
                "max": max_p,
            }
        )
        uv_acc = len(accessors)
        accessors.append(
            {
                "bufferView": uv_view,
                "componentType": 5126,  # FLOAT
                "count": nv,
                "type": "VEC2",
            }
        )
        idx_acc = len(accessors)
        accessors.append(
            {
                "bufferView": idx_view,
                "componentType": 5125,  # UNSIGNED_INT
                "count": ni,
                "type": "SCALAR",
            }
        )

        mesh_idx = len(meshes)
        meshes.append(
            {
                "name": f"{name}_Mesh{batch}",
                "primitives": [
                    {
                        "attributes": {"POSITION": pos_acc, "TEXCOORD_0": uv_acc},
                        "indices": idx_acc,
                        "material": 0,
                    }
                ],
            }
        )
        nodes.append({"name": f"{name}_Part{batch}", "mesh": mesh_idx})
        total_verts += nv
        total_tris += ni // 3

    pad4(bin_buf)

    gltf = {
        "asset": {"version": "2.0", "generator": "SalvandoDimensiones extract_gallery_meshes.py"},
        "scene": 0,
        "scenes": [{"name": name, "nodes": list(range(len(nodes)))}],
        "nodes": nodes,
        "meshes": meshes,
        "materials": [
            {
                "name": f"{name}_Material",
                "doubleSided": True,
                "pbrMetallicRoughness": {
                    "baseColorTexture": {"index": 0},
                    "metallicFactor": 0.0,
                    "roughnessFactor": 0.85,
                },
            }
        ],
        "textures": [{"sampler": 0, "source": 0}],
        "samplers": [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}],
        "images": [{"bufferView": png_view, "mimeType": "image/png", "name": f"{name}_Atlas"}],
        "bufferViews": buffer_views,
        "accessors": accessors,
        "buffers": [{"byteLength": len(bin_buf)}],
    }

    json_bytes = bytearray(json.dumps(gltf, separators=(",", ":")).encode("utf-8"))
    pad4(json_bytes, b" ")

    total_length = 12 + 8 + len(json_bytes) + 8 + len(bin_buf)
    header = struct.pack("<4sII", b"glTF", 2, total_length)
    json_chunk = struct.pack("<I4s", len(json_bytes), b"JSON") + bytes(json_bytes)
    bin_chunk = struct.pack("<I4s", len(bin_buf), b"BIN\x00") + bytes(bin_buf)

    out_path.write_bytes(header + json_chunk + bin_chunk)
    return mesh_count, total_verts, total_tris


def main() -> None:
    for name in BOSS_NAMES:
        boss_dir = ROOT / "art" / "Bosses" / name
        rbxmx_path = boss_dir / f"{name}MeshData.rbxmx"
        out_path = boss_dir / f"{name}.glb"
        if not rbxmx_path.is_file():
            raise FileNotFoundError(f"No existe {rbxmx_path}")
        mesh_count, verts, tris = build_glb(name, rbxmx_path, out_path)
        size_kb = out_path.stat().st_size / 1024
        print(f"OK: {out_path.relative_to(ROOT)} ({size_kb:.1f} KB, {mesh_count} mallas, {verts} verts, {tris} tris)")


if __name__ == "__main__":
    main()
