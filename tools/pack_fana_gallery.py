"""Package Fana into art/Galeria/GaleriaModelos.rbxmx (preserving all existing characters).

Uses pure Python 3.14 stdlib (compression.zstd, struct, base64, json, xml.etree).
Run via:
  python tools/pack_fana_gallery.py
"""
from pathlib import Path
import base64
import struct
import xml.etree.ElementTree as ET
from compression import zstd

ROOT = Path(__file__).resolve().parents[1]
FANA_DIR = ROOT / "art" / "Personajes" / "Fana"
RAW_ATLAS = FANA_DIR / "FanaAtlas_raw.rgba"
RAW_TRIS = FANA_DIR / "FanaTris_raw.bin"
GALLERY_PATH = ROOT / "art" / "Galeria" / "GaleriaModelos.rbxmx"
STANDALONE_OUT = FANA_DIR / "FanaGaleria.rbxmx"


def get_name(node: ET.Element) -> str:
    return node.find("./Properties/string[@name='Name']").text


def add_item(parent: ET.Element, cls: str, name: str, value=None) -> ET.Element:
    node = ET.SubElement(parent, "Item", {"class": cls})
    props = ET.SubElement(node, "Properties")
    ET.SubElement(props, "string", name="Name").text = name
    if value is not None:
        ET.SubElement(props, "int64" if cls == "IntValue" else "string", name="Value").text = str(value)
    return node


def encode_chunked(parent: ET.Element, name: str, raw_bytes: bytes) -> None:
    compressed = zstd.compress(raw_bytes, level=14)
    payload = base64.b64encode(compressed).decode("ascii")
    assert zstd.decompress(base64.b64decode(payload)) == raw_bytes, f"Round-trip failed for {name}"
    chunks = [payload[i:i + 88000] for i in range(0, len(payload), 88000)]
    for j, chunk in enumerate(chunks):
        add_item(parent, "StringValue", f"{name}_{j}", chunk)
    add_item(parent, "IntValue", f"{name}Count", len(chunks))


def main() -> None:
    atlas_bytes = RAW_ATLAS.read_bytes()
    assert len(atlas_bytes) == 1024 * 1024 * 4, f"Unexpected atlas byte size: {len(atlas_bytes)}"

    tris_blob = RAW_TRIS.read_bytes()
    (n_tris,) = struct.unpack_from("<I", tris_blob, 0)
    tri_stride = 3 * 5 * 4  # 3 verts * 5 float32 (x,y,z,u,v) = 60 bytes
    assert len(tris_blob) == 4 + n_tris * tri_stride

    tree = ET.parse(GALLERY_PATH)
    parent = tree.getroot().find("Item")
    assert get_name(parent) == "GaleriaModelos"

    # Snapshot every existing entry except Fana to guarantee zero corruption
    old_entries = {get_name(n): ET.tostring(n) for n in parent.findall("Item") if get_name(n) != "Fana"}
    for n in list(parent.findall("Item")):
        if get_name(n) == "Fana":
            parent.remove(n)

    folder = add_item(parent, "Folder", "Fana")
    encode_chunked(folder, "Atlas", atlas_bytes)

    batch_size = 5400
    batch_idx = 0
    for start in range(0, n_tris, batch_size):
        end = min(n_tris, start + batch_size)
        vert_map: dict[bytes, int] = {}
        indices: list[int] = []
        for ti in range(start, end):
            base_off = 4 + ti * tri_stride
            t_idx = []
            for vi in range(3):
                off = base_off + vi * 20
                key = tris_blob[off:off + 20]
                idx = vert_map.setdefault(key, len(vert_map))
                t_idx.append(idx)
            if len(set(t_idx)) < 3:
                continue
            indices.extend(t_idx)
        raw_mesh = struct.pack("<II", len(vert_map), len(indices)) + b"".join(vert_map) + struct.pack(f"<{len(indices)}I", *indices)
        encode_chunked(folder, f"Mesh{batch_idx}", raw_mesh)
        batch_idx += 1

    add_item(folder, "IntValue", "MeshCount", batch_idx)

    # Assign unique referents across Fana without touching existing entries' bytes
    existing_refs = {n.get("referent") for n in parent.iter("Item") if n is not folder and n not in list(folder.iter("Item"))}
    counter = 0
    for n in folder.iter("Item"):
        ref = f"RBXFANA{counter}"
        while ref in existing_refs:
            counter += 1
            ref = f"RBXFANA{counter}"
        n.set("referent", ref)
        existing_refs.add(ref)
        counter += 1

    # Strict byte-for-byte preservation assertion for existing characters
    new_other = {get_name(n): ET.tostring(n) for n in parent.findall("Item") if get_name(n) != "Fana"}
    assert old_entries == new_other, "Existing gallery entries changed unexpectedly!"
    all_refs = [n.get("referent") for n in tree.iter("Item")]
    assert len(set(all_refs)) == len(all_refs), "Duplicate referent IDs found!"

    tree.write(GALLERY_PATH, encoding="utf-8")

    # Save standalone fragment
    rbx = ET.Element("roblox", version="4")
    rbx.append(folder)
    ET.ElementTree(rbx).write(STANDALONE_OUT, encoding="utf-8")

    # Clean up temporary intermediate raw dumps
    RAW_ATLAS.unlink(missing_ok=True)
    RAW_TRIS.unlink(missing_ok=True)
    print(f"OK: Packed Fana ({n_tris} tris, {batch_idx} meshes) into {GALLERY_PATH.name} | preserved={list(old_entries.keys())}")
    print(f"Standalone: {STANDALONE_OUT} ({STANDALONE_OUT.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
