"""QA de reimportación FBX y hoja de poses de los 3 ataques de Vetto (Paso 2).

Salida:
- art/Personajes/Vetto/Ataques/Verificacion.json
- art/Personajes/Vetto/Ataques/Poses_Ataques.png
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
TOOLS_DIR = Path(__file__).resolve().parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

OUT_DIR = ROOT / "art" / "Personajes" / "Vetto" / "Ataques"
CLIPS_DIR = OUT_DIR / "Animaciones"
MANIFEST_PATH = OUT_DIR / "AttacksManifest.json"


def eval_verts(obj: bpy.types.Object) -> np.ndarray:
    deps = bpy.context.evaluated_depsgraph_get()
    ev = obj.evaluated_get(deps)
    me = ev.to_mesh()
    coords = np.empty(len(me.vertices) * 3, dtype=np.float64)
    me.vertices.foreach_get("co", coords)
    ev.to_mesh_clear()
    coords = coords.reshape((-1, 3))
    mw = np.array(ev.matrix_world, dtype=np.float64)
    homo = np.hstack([coords, np.ones((len(coords), 1), dtype=np.float64)])
    return (homo @ mw.T)[:, :3]


def main() -> None:
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    attacks = manifest["attacks"]

    report: dict = {"character": "Vetto", "step": 2, "attacks": {}}
    tile_paths: list[Path] = []
    tmp_dir = OUT_DIR / "_tmp_tiles"
    tmp_dir.mkdir(exist_ok=True)

    for name, info in attacks.items():
        fbx_path = OUT_DIR / info["file"]
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.fbx(filepath=str(fbx_path))

        meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
        arms = [o for o in bpy.context.scene.objects if o.type == "ARMATURE"]
        assert len(arms) == 1, f"{name}: se esperaba 1 armature"
        assert len(meshes) == 1, f"{name}: se esperaba 1 mesh"

        arm = arms[0]
        body = meshes[0]
        sc = bpy.context.scene
        sc.render.fps = int(manifest["fps"])
        frames = int(info["frames"])
        min_z = 999.0
        max_z = -999.0

        for f in range(1, frames + 1):
            sc.frame_set(f)
            verts = eval_verts(body)
            min_z = min(min_z, float(verts[:, 2].min()))
            max_z = max(max_z, float(verts[:, 2].max()))

        report["attacks"][name] = {
            "displayName": info["displayName"],
            "bones": len(arm.data.bones),
            "vertices": len(body.data.vertices),
            "triangles": len(body.data.polygons),
            "frames": frames,
            "minZ": round(min_z, 6),
            "maxZ": round(max_z, 4),
            "groundOk": min_z >= -0.02,
        }
        print(f"QA {name}: bones={len(arm.data.bones)} minZ={min_z:.5f} maxZ={max_z:.2f}", flush=True)

        # Render de pose clave en Workbench
        sample_f = int(info["sampleFrame"])
        sc.frame_set(sample_f)
        cam_data = bpy.data.cameras.new("Cam")
        cam_data.lens = 42.0
        cam_obj = bpy.data.objects.new("Cam", cam_data)
        sc.collection.objects.link(cam_obj)
        sc.camera = cam_obj
        cam_obj.location = (11.5, -17.5, 8.2)
        target = Vector((0.0, 0.0, 4.8))
        cam_obj.rotation_euler = (target - cam_obj.location).to_track_quat("-Z", "Y").to_euler()

        sc.render.engine = "BLENDER_WORKBENCH"
        sc.display.shading.light = "STUDIO"
        sc.display.shading.color_type = "TEXTURE"
        sc.display.shading.show_shadows = True
        sc.render.resolution_x = 512
        sc.render.resolution_y = 512
        sc.render.resolution_percentage = 100
        sc.render.image_settings.file_format = "PNG"
        tile_path = tmp_dir / f"{name}.png"
        sc.render.filepath = str(tile_path)
        bpy.ops.render.render(write_still=True)
        tile_paths.append(tile_path)

        # Para Garra de Oso (Attack_BeastMagic), renderizar hoja 4x2 con los 8 cuadros guía
        if name == "Attack_BeastMagic":
            panel_frames = [1, 9, 22, 29, 32, 37, 46, 57]
            # Ángulo lateral derecho tres cuartos (igual que la lámina de referencia: mira hacia la derecha)
            cam_obj.location = (-16.5, -10.5, 6.2)
            target_side = Vector((0.0, -0.5, 4.9))
            cam_obj.rotation_euler = (target_side - cam_obj.location).to_track_quat("-Z", "Y").to_euler()
            sc.render.resolution_x = 384
            sc.render.resolution_y = 384
            panel_paths: list[Path] = []
            for idx_p, pf in enumerate(panel_frames, start=1):
                sc.frame_set(pf)
                pp = tmp_dir / f"garra_p{idx_p}.png"
                sc.render.filepath = str(pp)
                bpy.ops.render.render(write_still=True)
                panel_paths.append(pp)

            # Componer 4x2 (fila superior cuadros 1-4, fila inferior cuadros 5-8)
            p_imgs = [bpy.data.images.load(str(pp)) for pp in panel_paths]
            pw, ph = p_imgs[0].size[0], p_imgs[0].size[1]
            grid = np.zeros((ph * 2, pw * 4, 4), dtype=np.float32)
            for idx_p, im in enumerate(p_imgs):
                arr = np.empty(pw * ph * 4, dtype=np.float32)
                im.pixels.foreach_get(arr)
                tile = arr.reshape((ph, pw, 4))
                # En Blender pixels van de abajo hacia arriba: fila superior es row=1
                row = 1 if idx_p < 4 else 0
                col = idx_p % 4
                grid[row * ph : (row + 1) * ph, col * pw : (col + 1) * pw, :] = tile
            grid_im = bpy.data.images.new("Poses_GarraDeOso_8Cuadros", width=pw * 4, height=ph * 2, alpha=True)
            grid_im.pixels.foreach_set(np.ascontiguousarray(grid.ravel()))
            grid_im.filepath_raw = str(OUT_DIR / "Poses_GarraDeOso_8Cuadros.png")
            grid_im.file_format = "PNG"
            grid_im.save()
            for pp in panel_paths:
                pp.unlink(missing_ok=True)
            print("OK Poses_GarraDeOso_8Cuadros.png", flush=True)

    # Unir los 3 tiles en horizontal (1536x512)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    imgs = [bpy.data.images.load(str(p)) for p in tile_paths]
    w, h = imgs[0].size[0], imgs[0].size[1]
    sheet = np.zeros((h, w * len(imgs), 4), dtype=np.float32)
    for i, im in enumerate(imgs):
        arr = np.empty(w * h * 4, dtype=np.float32)
        im.pixels.foreach_get(arr)
        sheet[:, i * w : (i + 1) * w, :] = arr.reshape((h, w, 4))

    out_im = bpy.data.images.new("Poses_Ataques", width=w * len(imgs), height=h, alpha=True)
    out_im.pixels.foreach_set(np.ascontiguousarray(sheet.ravel()))
    out_im.filepath_raw = str(OUT_DIR / "Poses_Ataques.png")
    out_im.file_format = "PNG"
    out_im.save()

    for p in tile_paths:
        p.unlink(missing_ok=True)
    tmp_dir.rmdir()

    (OUT_DIR / "Verificacion.json").write_text(
        json.dumps(report, indent=2, ensure_ascii=False), encoding="utf-8"
    )
    print("OK Verificacion Paso 2 + Poses_Ataques.png", flush=True)


if __name__ == "__main__":
    main()
