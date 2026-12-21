"""Optimize, rig, weight, audit, and export Fana (Miniboss) for Roblox.

Preserves original design, colors, proportions, UVs, symmetrical T-pose,
and exact height (1.680 m = 6.000 Roblox studs at 1 stud = 0.28 m).
Keeps original .blend untouched in art/Personajes/Fana/Original/.

Run via:
  blender --background --factory-startup --python-exit-code 1 --python tools/optimize_fana_roblox.py
"""
import os
import json
import math
import struct
import shutil
import numpy as np
from pathlib import Path
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

REPO_ROOT = Path(__file__).resolve().parents[1]
SRC_BLEND = Path(r"C:\Users\Usuario 1\.gemini\antigravity\scratch\roblox-miniboss-character\models\miniboss_character.blend")
SRC_FACE = Path(r"C:\Users\Usuario 1\.gemini\antigravity\scratch\roblox-miniboss-character\textures\face_anime.png")

OUT_DIR = REPO_ROOT / "art" / "Personajes" / "Fana"
ORIG_DIR = OUT_DIR / "Original"
TEX_DIR = OUT_DIR / "Texturas"

ORIG_BLEND_COPY = ORIG_DIR / "miniboss_character_original.blend"
FACE_TEX_DST = TEX_DIR / "face_anime.png"
ATLAS_PNG = TEX_DIR / "Fana_Atlas.png"
RAW_ATLAS = OUT_DIR / "FanaAtlas_raw.rgba"
RAW_TRIS = OUT_DIR / "FanaTris_raw.bin"

BLEND_OUT = OUT_DIR / "Fana.blend"
FBX_OUT = OUT_DIR / "Fana.fbx"
GLB_OUT = OUT_DIR / "Fana.glb"

STUD = 0.28
TARGET_HEIGHT = 6.00 * STUD  # 1.680 m


def clamp01(v: float) -> float:
    return 0.0 if v < 0.0 else (1.0 if v > 1.0 else v)


def linear_to_srgb(rgb):
    rgb = np.clip(np.asarray(rgb, dtype=np.float32), 0.0, 1.0)
    return np.where(rgb <= 0.0031308, rgb * 12.92, 1.055 * np.power(rgb, 1.0 / 2.4) - 0.055)


def compute_world_bbox(objs):
    mins = Vector((1e9, 1e9, 1e9))
    maxs = Vector((-1e9, -1e9, -1e9))
    depsgraph = bpy.context.evaluated_depsgraph_get()
    for obj in objs:
        if obj.type != "MESH":
            continue
        ev = obj.evaluated_get(depsgraph)
        for corner in ev.bound_box:
            wc = ev.matrix_world @ Vector(corner)
            mins.x = min(mins.x, wc.x)
            mins.y = min(mins.y, wc.y)
            mins.z = min(mins.z, wc.z)
            maxs.x = max(maxs.x, wc.x)
            maxs.y = max(maxs.y, wc.y)
            maxs.z = max(maxs.z, wc.z)
    return mins, maxs


def clean_and_optimize_mesh(obj, decimate_ratio=None):
    """Remove doubles, degenerate faces, loose verts; optional gentle decimate."""
    me = obj.data
    tris_before = sum(max(0, len(p.vertices) - 2) for p in me.polygons)

    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=0.0005)
    # Remove degenerate/zero-area faces
    bad_faces = [f for f in bm.faces if f.calc_area() < 1e-10]
    if bad_faces:
        bmesh.ops.delete(bm, geom=bad_faces, context="FACES_ONLY")
    # Remove loose vertices
    loose_verts = [v for v in bm.verts if not v.link_faces]
    if loose_verts:
        bmesh.ops.delete(bm, geom=loose_verts, context="VERTS")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    me.update()

    if decimate_ratio is not None and decimate_ratio < 1.0:
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        mod = obj.modifiers.new("OptDecimate", "DECIMATE")
        mod.decimate_type = "COLLAPSE"
        mod.ratio = decimate_ratio
        bpy.ops.object.modifier_apply(modifier=mod.name)

    tris_after = sum(max(0, len(p.vertices) - 2) for p in me.polygons)
    return tris_before, tris_after


def create_humanoid_armature():
    """Create 17-bone SalvandoDimensiones humanoid armature (matching Madara/Vetto)."""
    arm_data = bpy.data.armatures.new("Fana")
    arm_obj = bpy.data.objects.new("Fana", arm_data)
    bpy.context.scene.collection.objects.link(arm_obj)
    arm_obj.show_in_front = True

    bpy.ops.object.select_all(action="DESELECT")
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")

    eb = arm_data.edit_bones

    def add_bone(name, head_s, tail_s, parent_name=None, connected=False):
        b = eb.new(name)
        b.head = Vector(head_s) * STUD
        b.tail = Vector(tail_s) * STUD
        b.use_deform = True
        if parent_name:
            b.parent = eb[parent_name]
            b.use_connect = connected
        return b

    # Core spine & head
    add_bone("Root",   (0.0, 0.0, 2.35), (0.0, 0.0, 2.95), None, False)
    add_bone("Spine",  (0.0, 0.0, 2.95), (0.0, 0.0, 4.25), "Root", True)
    add_bone("Head",   (0.0, 0.0, 4.25), (0.0, 0.0, 5.65), "Spine", True)
    # Secondary motion bones (matching Madara/Vetto 17-bone standard)
    add_bone("Mane",   (0.0, 0.35, 4.75), (0.0, 0.72, 2.85), "Spine", False)
    add_bone("Mantle", (0.0, 0.25, 2.78), (0.0, 0.90, 0.95), "Root", False)

    # Symmetrical T-pose arms
    for side, s in ((".L", 1.0), (".R", -1.0)):
        add_bone("UpperArm" + side, (s * 0.86, 0.0, 3.60), (s * 1.62, 0.0, 3.60), "Spine", False)
        add_bone("Forearm" + side,  (s * 1.62, 0.0, 3.60), (s * 2.24, 0.0, 3.60), "UpperArm" + side, True)
        add_bone("Hand" + side,     (s * 2.24, 0.0, 3.60), (s * 2.72, 0.0, 3.60), "Forearm" + side, True)

    # Symmetrical legs
    for side, s in ((".L", 1.0), (".R", -1.0)):
        add_bone("Thigh" + side, (s * 0.44, 0.0, 2.35), (s * 0.44, 0.0, 1.32), "Root", False)
        add_bone("Shin" + side,  (s * 0.44, 0.0, 1.32), (s * 0.44, 0.0, 0.32), "Thigh" + side, True)
        add_bone("Foot" + side,  (s * 0.44, 0.0, 0.32), (s * 0.44, -0.35, 0.10), "Shin" + side, True)

    bpy.ops.object.mode_set(mode="OBJECT")

    # Verify exact chain continuity & count
    bones = arm_data.bones
    assert len(bones) == 17, f"Expected 17 bones, got {len(bones)}"
    for s in (".L", ".R"):
        for parent, kid in [("UpperArm", "Forearm"), ("Forearm", "Hand"), ("Thigh", "Shin"), ("Shin", "Foot")]:
            a, b = bones[parent + s], bones[kid + s]
            assert b.parent == a
            gap = (b.head_local - a.tail_local).length
            assert gap < 1e-5, f"Bone gap {parent+s}->{kid+s}: {gap}"
    return arm_obj


def set_vertex_weights(obj, weights_map):
    """Assign normalized vertex weights (max 4 influences) cleanly."""
    obj.vertex_groups.clear()
    used_bones = sorted({b for wl in weights_map for b, w in wl if w > 1e-5})
    vgs = {b: obj.vertex_groups.new(name=b) for b in used_bones}
    for vi, wl in enumerate(weights_map):
        filtered = [(b, w) for b, w in wl if w > 1e-5]
        filtered.sort(key=lambda x: -x[1])
        filtered = filtered[:4]
        total = sum(w for _, w in filtered)
        assert total > 0.0, f"Zero weight on {obj.name} vert {vi}"
        for b, w in filtered:
            vgs[b].add([vi], w / total, "REPLACE")


def bind_and_weight_meshes(arm_obj, meshes):
    """Parent every separate mesh to Fana armature, add Armature modifier, and paint clean weights."""
    for obj in meshes:
        obj.parent = arm_obj
        obj.matrix_parent_inverse = arm_obj.matrix_world.inverted()
        for m in list(obj.modifiers):
            if m.type == "ARMATURE":
                obj.modifiers.remove(m)
        mod = obj.modifiers.new("Armature", "ARMATURE")
        mod.object = arm_obj
        mod.use_vertex_groups = True

        me = obj.data
        name = obj.name
        wlist = []
        for v in me.vertices:
            wc = obj.matrix_world @ v.co
            xs, ys, zs = wc.x / STUD, wc.y / STUD, wc.z / STUD
            side = ".L" if xs >= 0.0 else ".R"
            ax = abs(xs)

            if name == "Body_Head":
                t = clamp01((zs - 4.12) / (4.42 - 4.12))
                wlist.append([("Spine", 1.0 - t), ("Head", t)])
            elif name == "Accessory_ForeheadJewel":
                wlist.append([("Head", 1.0)])
            elif name == "Accessory_Hair":
                if ys > 0.18:
                    t = clamp01((4.70 - zs) / (4.70 - 3.70))
                    wlist.append([("Head", 1.0 - t), ("Mane", t)])
                else:
                    wlist.append([("Head", 1.0)])
            elif name == "Body_Torso":
                t = clamp01((zs - 2.65) / (3.10 - 2.65))
                wlist.append([("Root", 1.0 - t), ("Spine", t)])
            elif name in ("Accessory_ShoulderCape", "Accessory_CapeGoldPatterns", "Accessory_ChestOrnaments"):
                wlist.append([("Spine", 1.0)])
            elif name in ("Accessory_BeltAndBag", "Accessory_BagGoldRose"):
                wlist.append([("Root", 1.0)])
            elif name == "Accessory_BurgundyTunic":
                t = clamp01((2.68 - zs) / (2.68 - 1.95))
                wlist.append([("Root", 1.0 - t), ("Mantle", t)])
            elif name == "Body_Arms":
                if ax <= 1.48:
                    wlist.append([("UpperArm" + side, 1.0)])
                elif ax < 1.76:
                    t = clamp01((ax - 1.48) / 0.28)
                    wlist.append([("UpperArm" + side, 1.0 - t), ("Forearm" + side, t)])
                elif ax <= 2.14:
                    wlist.append([("Forearm" + side, 1.0)])
                elif ax < 2.34:
                    t = clamp01((ax - 2.14) / 0.20)
                    wlist.append([("Forearm" + side, 1.0 - t), ("Hand" + side, t)])
                else:
                    wlist.append([("Hand" + side, 1.0)])
            elif name == "Body_Legs":
                if zs >= 1.46:
                    wlist.append([("Thigh" + side, 1.0)])
                elif zs > 1.18:
                    t = clamp01((1.46 - zs) / 0.28)
                    wlist.append([("Thigh" + side, 1.0 - t), ("Shin" + side, t)])
                elif zs >= 0.44:
                    wlist.append([("Shin" + side, 1.0)])
                elif zs > 0.28:
                    t = clamp01((0.44 - zs) / 0.16)
                    wlist.append([("Shin" + side, 1.0 - t), ("Foot" + side, t)])
                else:
                    wlist.append([("Foot" + side, 1.0)])
            elif name == "Accessory_Boots":
                if zs >= 0.46:
                    wlist.append([("Shin" + side, 1.0)])
                elif zs > 0.38:
                    t = clamp01((0.46 - zs) / 0.08)
                    wlist.append([("Shin" + side, 1.0 - t), ("Foot" + side, t)])
                else:
                    wlist.append([("Foot" + side, 1.0)])
            else:
                raise ValueError(f"Unhandled mesh object: {name}")

        set_vertex_weights(obj, wlist)

    # Audit weights & verify every bone moves vertices
    bone_counts = {b.name: 0 for b in arm_obj.data.bones}
    for obj in meshes:
        for v in obj.data.vertices:
            assert 1 <= len(v.groups) <= 4, f"Bad group count on {obj.name}:{v.index}"
            s = sum(g.weight for g in v.groups)
            assert abs(s - 1.0) < 1e-4, f"Unnormalized weight on {obj.name}:{v.index}: {s}"
            for g in v.groups:
                bone_counts[obj.vertex_groups[g.group].name] += 1
    assert all(c > 0 for c in bone_counts.values()), f"Unused bones: {[k for k, v in bone_counts.items() if v == 0]}"
    return bone_counts


def pose_sanity_check(arm_obj, meshes):
    """Briefly test arm/leg bone deformation in-memory then reset to exact rest T-pose."""
    bpy.context.view_layer.update()
    pb = arm_obj.pose.bones
    pb["UpperArm.L"].rotation_mode = "XYZ"
    pb["UpperArm.R"].rotation_mode = "XYZ"
    pb["Thigh.L"].rotation_mode = "XYZ"
    pb["Head"].rotation_mode = "XYZ"
    pb["UpperArm.L"].rotation_euler = Euler((0.0, 0.0, math.radians(-30.0)), "XYZ")
    pb["UpperArm.R"].rotation_euler = Euler((0.0, 0.0, math.radians(30.0)), "XYZ")
    pb["Thigh.L"].rotation_euler = Euler((math.radians(-20.0), 0.0, 0.0), "XYZ")
    pb["Head"].rotation_euler = Euler((0.0, 0.0, math.radians(15.0)), "XYZ")
    bpy.context.view_layer.update()

    dg = bpy.context.evaluated_depsgraph_get()
    for obj in meshes:
        ev = obj.evaluated_get(dg)
        me = ev.to_mesh()
        for v in me.vertices:
            assert math.isfinite(v.co.x) and math.isfinite(v.co.y) and math.isfinite(v.co.z)
        ev.to_mesh_clear()

    # Reset back to exact symmetrical rest T-pose
    for b in pb:
        b.location = (0.0, 0.0, 0.0)
        b.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
        b.rotation_euler = (0.0, 0.0, 0.0)
        b.scale = (1.0, 1.0, 1.0)
    bpy.context.view_layer.update()


def build_gallery_atlas_and_dump(meshes):
    """Build 1024x1024 top-down EditableImage atlas & raw triangle dump for pack_fana_gallery.py."""
    # Top-down buffer (row 0 = top of image, matches Roblox EditableImage WritePixelsBuffer)
    atlas = np.zeros((1024, 1024, 4), dtype=np.uint8)
    atlas[:, :, 3] = 255

    # Load face_anime.png (1024x1024 bottom-up in Blender), downsample to 512x512, flip to top-down
    face_img = bpy.data.images.load(str(FACE_TEX_DST), check_existing=True)
    fw, fh = face_img.size
    fbuf = np.empty(fw * fh * 4, dtype=np.float32)
    face_img.pixels.foreach_get(fbuf)
    fbuf = fbuf.reshape((fh, fw, 4))
    # Downsample cleanly by 2x2 block average
    f512 = fbuf.reshape((512, 2, 512, 2, 4)).mean(axis=(1, 3))
    f512_topdown = np.round(np.clip(f512[::-1, :, :], 0.0, 1.0) * 255.0).astype(np.uint8)
    atlas[0:512, 0:512, :] = f512_topdown

    # Collect solid materials and place 64x64 swatches in bottom half (rows 512..1023 -> 16 cols x 8 rows)
    solid_mats = []
    for obj in meshes:
        for m in obj.data.materials:
            if m and m.name != "Mat_FaceAnime" and m not in solid_mats:
                solid_mats.append(m)
    assert len(solid_mats) <= 128

    mat_uv = {}
    for idx, m in enumerate(solid_mats):
        bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        col_lin = bsdf.inputs["Base Color"].default_value[:3]
        col_srgb = np.round(linear_to_srgb(col_lin) * 255.0).astype(np.uint8)
        col = idx % 16
        row = idx // 16
        x0, y0 = col * 64, 512 + row * 64
        atlas[y0:y0 + 64, x0:x0 + 64, :3] = col_srgb
        atlas[y0:y0 + 64, x0:x0 + 64, 3] = 255
        mat_uv[m.name] = ((x0 + 32.0) / 1024.0, (y0 + 32.0) / 1024.0)

    # Save right-side-up preview PNG of the atlas (flip back to Blender bottom-up)
    atlas_img = bpy.data.images.new("Fana_Atlas", width=1024, height=1024, alpha=True)
    atlas_bu = (atlas[::-1, :, :].astype(np.float32) / 255.0).ravel()
    atlas_img.pixels.foreach_set(atlas_bu)
    atlas_img.filepath_raw = str(ATLAS_PNG)
    atlas_img.file_format = "PNG"
    atlas_img.save()
    bpy.data.images.remove(atlas_img)

    # Gather all triangles in Roblox coordinates: (x, z, -y) so character faces +Z
    graph = bpy.context.evaluated_depsgraph_get()
    tris_xyz = []
    tris_uv = []
    for obj in meshes:
        ev = obj.evaluated_get(graph)
        me = ev.data
        me.calc_loop_triangles()
        uv_layer = me.uv_layers.active
        mw = ev.matrix_world
        for tri in me.loop_triangles:
            mat = me.materials[tri.material_index]
            is_face = (mat is not None and mat.name == "Mat_FaceAnime" and uv_layer is not None)
            pts = []
            uvs = []
            for li, vi in zip(tri.loops, tri.vertices):
                w = mw @ me.vertices[vi].co
                pts.append((w.x, w.z, -w.y))
                if is_face:
                    u, v = uv_layer.data[li].uv
                    # Top-left quadrant of top-down 1024x1024 atlas
                    uvs.append((clamp01(u) * 0.5, (1.0 - clamp01(v)) * 0.5))
                else:
                    uvs.append(mat_uv[mat.name])
            tris_xyz.append(pts)
            tris_uv.append(uvs)

    xyz_arr = np.asarray(tris_xyz, dtype=np.float32)
    uv_arr = np.asarray(tris_uv, dtype=np.float32)
    # Normalize to 12.0 studs tall seated at Y=0.0 matching Vetto/Madara gallery convention
    flat = xyz_arr.reshape(-1, 3)
    lo = flat.min(axis=0)
    hi = flat.max(axis=0)
    scale = 12.0 / float(hi[1] - lo[1])
    cx = float((lo[0] + hi[0]) * 0.5)
    cz = float((lo[2] + hi[2]) * 0.5)
    xyz_arr[..., 0] = (xyz_arr[..., 0] - cx) * scale
    xyz_arr[..., 1] = (xyz_arr[..., 1] - float(lo[1])) * scale
    xyz_arr[..., 2] = (xyz_arr[..., 2] - cz) * scale

    RAW_ATLAS.write_bytes(atlas.tobytes())
    buf = bytearray(struct.pack("<I", len(xyz_arr)))
    for ti in range(len(xyz_arr)):
        for vi in range(3):
            buf.extend(struct.pack(
                "<5f",
                float(xyz_arr[ti, vi, 0]),
                float(xyz_arr[ti, vi, 1]),
                float(xyz_arr[ti, vi, 2]),
                float(uv_arr[ti, vi, 0]),
                float(uv_arr[ti, vi, 1]),
            ))
    RAW_TRIS.write_bytes(bytes(buf))
    print(f"Gallery raw dump: {len(xyz_arr)} tris, {len(solid_mats)} solid swatches, atlas={ATLAS_PNG.name}")
    return len(xyz_arr)


def verify_export(path, is_fbx=True):
    """Round-trip verify exported FBX or GLB in a clean empty scene."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if is_fbx:
        bpy.ops.import_scene.fbx(filepath=str(path))
    else:
        bpy.ops.import_scene.gltf(filepath=str(path))
    bpy.context.view_layer.update()
    arms = [o for o in bpy.context.scene.objects if o.type == "ARMATURE"]
    # Exclude glTF importer's hidden bone-display helper mesh (e.g. Icosphere)
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH" and o.name.startswith(("Body_", "Accessory_"))]
    all_meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    if len(all_meshes) != len(meshes):
        print(f"  (ignored helper meshes in {path.name}: {[o.name for o in all_meshes if o not in meshes]})")
    assert len(arms) == 1, f"{path.name}: expected 1 armature, got {len(arms)}"
    arm = arms[0]
    assert len(arm.data.bones) == 17, f"{path.name}: expected 17 bones, got {len(arm.data.bones)}"
    bmin, bmax = compute_world_bbox(meshes)
    h = bmax.z - bmin.z
    tris = sum(sum(max(0, len(p.vertices) - 2) for p in o.data.polygons) for o in meshes)
    has_img = any(
        (n.type == "TEX_IMAGE" and n.image is not None)
        for m in bpy.data.materials
        for n in m.node_tree.nodes
    )
    assert abs(h - TARGET_HEIGHT) < 0.01, f"{path.name}: height mismatch {h:.4f}m (expected {TARGET_HEIGHT:.4f}m)"
    assert has_img, f"{path.name}: missing image texture"
    print(f"VERIFY {path.name}: arms=1 (17 bones), meshes={len(meshes)}, tris={tris}, H={h:.4f}m ({h/STUD:.3f} studs), tex_ok={has_img}")


def main():
    ORIG_DIR.mkdir(parents=True, exist_ok=True)
    TEX_DIR.mkdir(parents=True, exist_ok=True)

    # Preserve untouched original backups
    shutil.copy2(SRC_BLEND, ORIG_BLEND_COPY)
    shutil.copy2(SRC_FACE, FACE_TEX_DST)

    bpy.ops.wm.open_mainfile(filepath=str(SRC_BLEND))
    bpy.context.preferences.filepaths.save_version = 0

    # Remove old un-rigged root Empty and any non-mesh helpers
    for obj in list(bpy.context.scene.objects):
        if obj.type != "MESH":
            bpy.data.objects.remove(obj, do_unlink=True)

    meshes = sorted([o for o in bpy.context.scene.objects if o.type == "MESH"], key=lambda o: o.name)
    for obj in meshes:
        obj.matrix_world = obj.matrix_world.copy()
        obj.parent = None

    # 1) Geometry cleanup & light optimization preserving exact appearance
    tot_before = tot_after = 0
    decimate_map = {
        "Accessory_ChestOrnaments": 0.72,
        "Accessory_Hair": 0.80,
    }
    print("=== OPTIMIZATION REPORT ===")
    for obj in meshes:
        tb, ta = clean_and_optimize_mesh(obj, decimate_map.get(obj.name))
        tot_before += tb
        tot_after += ta
        print(f"  {obj.name:28s}: {tb:5d} -> {ta:5d} tris")
    print(f"TOTAL TRIS: {tot_before} -> {tot_after} ({(1 - tot_after / tot_before) * 100:.1f}% reduction)")

    # Confirm exact 6.000-stud height grounded at Z=0
    bmin, bmax = compute_world_bbox(meshes)
    cur_h = bmax.z - bmin.z
    if abs(cur_h - TARGET_HEIGHT) > 0.001 or abs(bmin.z) > 0.001:
        sf = TARGET_HEIGHT / cur_h
        for obj in meshes:
            for v in obj.data.vertices:
                v.co.x *= sf
                v.co.y *= sf
                v.co.z = (v.co.z - bmin.z) * sf
            obj.data.update()
        bmin, bmax = compute_world_bbox(meshes)
    print(f"Height check: Z=[{bmin.z:.4f}, {bmax.z:.4f}] m => {(bmax.z - bmin.z)/STUD:.3f} studs")

    # 2) Simple optimized materials — re-link face texture to project folder and pack
    face_mat = bpy.data.materials.get("Mat_FaceAnime")
    if face_mat:
        nt = face_mat.node_tree
        tex_node = next((n for n in nt.nodes if n.type == "TEX_IMAGE"), None)
        if tex_node:
            img = bpy.data.images.load(str(FACE_TEX_DST), check_existing=False)
            img.colorspace_settings.name = "sRGB"
            img.pack()
            tex_node.image = img

    # 3) Create humanoid 17-bone armature & bind/weight all 13 separate objects
    arm_obj = create_humanoid_armature()
    bone_counts = bind_and_weight_meshes(arm_obj, meshes)
    pose_sanity_check(arm_obj, meshes)
    print("Bone vertex counts:", json.dumps(bone_counts))

    # Ensure everything sits in clean single scene with zero cameras/lights
    bpy.ops.object.select_all(action="DESELECT")
    arm_obj.select_set(True)
    for obj in meshes:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj

    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND_OUT), compress=True)
    print(f"Saved BLEND: {BLEND_OUT} ({BLEND_OUT.stat().st_size} bytes)")

    # 4) Export Roblox-compatible FBX and GLB
    bpy.ops.export_scene.fbx(
        filepath=str(FBX_OUT),
        use_selection=True,
        object_types={"ARMATURE", "MESH"},
        apply_scale_options="FBX_SCALE_ALL",
        axis_forward="-Z",
        axis_up="Y",
        add_leaf_bones=False,
        use_mesh_modifiers=False,
        path_mode="COPY",
        embed_textures=True,
        bake_anim=False,
    )
    print(f"Saved FBX: {FBX_OUT} ({FBX_OUT.stat().st_size} bytes)")

    bpy.ops.export_scene.gltf(
        filepath=str(GLB_OUT),
        export_format="GLB",
        use_selection=True,
        export_skins=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_apply=False,
    )
    print(f"Saved GLB: {GLB_OUT} ({GLB_OUT.stat().st_size} bytes)")

    # 5) Build gallery atlas + intermediate dump (before re-importing for verification)
    build_gallery_atlas_and_dump(meshes)

    # 6) Round-trip verify both FBX and GLB
    verify_export(FBX_OUT, is_fbx=True)
    verify_export(GLB_OUT, is_fbx=False)
    print("FANA OPTIMIZE + RIG + EXPORT OK")


if __name__ == "__main__":
    main()
