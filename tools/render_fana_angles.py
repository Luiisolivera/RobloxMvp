"""Render all angles (Front, Back, Left, Right, Top, 3/4) + close-ups of Fana.blend.

Does NOT modify Fana.blend.
Run via:
  blender --background --factory-startup --python-exit-code 1 --python tools/render_fana_angles.py
"""
import os
from pathlib import Path
import numpy as np
import bpy
from mathutils import Vector

REPO_ROOT = Path(__file__).resolve().parents[1]
FANA_DIR = REPO_ROOT / "art" / "Personajes" / "Fana"
BLEND_PATH = FANA_DIR / "Fana.blend"
RENDER_DIR = FANA_DIR / "Renders"


def get_world_bbox(objs):
    mins = Vector((1e9, 1e9, 1e9))
    maxs = Vector((-1e9, -1e9, -1e9))
    dg = bpy.context.evaluated_depsgraph_get()
    for obj in objs:
        if obj.type != "MESH":
            continue
        ev = obj.evaluated_get(dg)
        for corner in ev.bound_box:
            wc = ev.matrix_world @ Vector(corner)
            mins.x = min(mins.x, wc.x)
            mins.y = min(mins.y, wc.y)
            mins.z = min(mins.z, wc.z)
            maxs.x = max(maxs.x, wc.x)
            maxs.y = max(maxs.y, wc.y)
            maxs.z = max(maxs.z, wc.z)
    return mins, maxs


def add_area_light(name, location, target, energy, size, color=(1.0, 1.0, 1.0)):
    ld = bpy.data.lights.new(name=name, type="AREA")
    ld.energy = energy
    ld.size = size
    ld.color = color
    lo = bpy.data.objects.new(name, ld)
    bpy.context.scene.collection.objects.link(lo)
    lo.location = Vector(location)
    lo.rotation_euler = (Vector(target) - lo.location).to_track_quat("-Z", "Y").to_euler()


def point_camera(cam_obj, loc, target):
    cam_obj.location = Vector(loc)
    cam_obj.rotation_euler = (Vector(target) - cam_obj.location).to_track_quat("-Z", "Y").to_euler()


def load_img_rgba(path):
    img = bpy.data.images.load(str(path), check_existing=False)
    w, h = img.size
    arr = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(arr)
    bpy.data.images.remove(img)
    return arr.reshape((h, w, 4))


def save_grid(paths, cols, rows, out_path):
    imgs = [load_img_rgba(p) for p in paths]
    h, w, _ = imgs[0].shape
    grid = np.zeros((rows * h, cols * w, 4), dtype=np.float32)
    grid[..., 3] = 1.0
    for idx, im in enumerate(imgs):
        r, c = idx // cols, idx % cols
        y0 = (rows - 1 - r) * h
        x0 = c * w
        grid[y0:y0 + h, x0:x0 + w, :] = im
    out = bpy.data.images.new("grid_tmp", width=cols * w, height=rows * h, alpha=True)
    out.pixels.foreach_set(grid.ravel())
    out.filepath_raw = str(out_path)
    out.file_format = "PNG"
    out.save()
    bpy.data.images.remove(out)
    print(f"Saved grid: {out_path}")


def main():
    RENDER_DIR.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.open_mainfile(filepath=str(BLEND_PATH))
    scene = bpy.context.scene

    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 24
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.03
    try:
        scene.cycles.use_denoising = True
    except Exception:
        pass
    scene.cycles.max_bounces = 4
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    vts = [i.identifier for i in scene.view_settings.bl_rna.properties["view_transform"].enum_items]
    scene.view_settings.view_transform = "AgX" if "AgX" in vts else "Standard"
    scene.view_settings.exposure = -0.75

    world = bpy.data.worlds.new("PreviewWorld")
    scene.world = world
    bg = next((n for n in world.node_tree.nodes if n.type == "BACKGROUND"), None)
    if bg:
        bg.inputs[0].default_value = (0.12, 0.125, 0.14, 1.0)
        bg.inputs[1].default_value = 0.9

    meshes = [o for o in scene.objects if o.type == "MESH"]
    bmin, bmax = get_world_bbox(meshes)
    center = (bmin + bmax) * 0.5
    size = bmax - bmin

    add_area_light("KeyLight", (2.6, -3.6, 2.7), (0.0, 0.0, 0.9), energy=155.0, size=2.6, color=(1.0, 0.98, 0.95))
    add_area_light("FillLight", (-2.8, -2.8, 1.8), (0.0, 0.0, 0.9), energy=80.0, size=3.2, color=(0.90, 0.94, 1.0))
    add_area_light("BackKey", (-1.8, 3.6, 2.4), (0.0, 0.0, 0.9), energy=145.0, size=2.8, color=(0.98, 0.98, 1.0))
    add_area_light("RimRight", (2.5, 2.6, 2.0), (0.0, 0.0, 1.0), energy=85.0, size=2.2, color=(1.0, 0.97, 0.95))
    add_area_light("TopSoft", (0.0, -0.5, 3.8), (0.0, 0.0, 1.0), energy=45.0, size=2.8, color=(1.0, 0.99, 0.98))

    cd = bpy.data.cameras.new("Cam")
    cam_obj = bpy.data.objects.new("Cam", cd)
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    dist = 4.2
    scene.render.resolution_x = 720
    scene.render.resolution_y = 720
    cd.type = "ORTHO"
    cd.ortho_scale = max(size.z, size.x) * 1.12

    full_views = [
        ("01_Frente.png", (0.0, -dist, center.z), center),
        ("02_Espalda.png", (0.0, dist, center.z), center),
        ("03_Izquierda.png", (dist, 0.0, center.z), center),
        ("04_Derecha.png", (-dist, 0.0, center.z), center),
        ("05_Superior.png", (0.0, -0.02, dist + 0.8), (0.0, 0.0, center.z)),
    ]
    sheet_paths = []
    for fname, loc, tgt in full_views:
        point_camera(cam_obj, loc, tgt)
        out_p = RENDER_DIR / fname
        scene.render.filepath = str(out_p)
        bpy.ops.render.render(write_still=True)
        sheet_paths.append(out_p)

    cd.type = "PERSP"
    cd.lens = 50.0
    point_camera(cam_obj, (2.25, -3.25, 1.38), (0.0, 0.0, 0.86))
    p34 = RENDER_DIR / "06_TresCuartos.png"
    scene.render.filepath = str(p34)
    bpy.ops.render.render(write_still=True)
    sheet_paths.append(p34)

    save_grid(sheet_paths, cols=3, rows=2, out_path=RENDER_DIR / "Fana_TodosLosAngulos.png")


if __name__ == "__main__":
    main()
