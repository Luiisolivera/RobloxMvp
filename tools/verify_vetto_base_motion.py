"""Verificador QA + hoja visual de poses para MovimientosBase de Vetto.

Parte A: Reimporta en limpio Vetto_MovimientosBase.fbx y los 13 FBX animados,
         compara geometría, huesos, pesos, cierre de loop, error de vértices
         y contacto con el suelo. Guarda Verificacion.json.
Parte B: Renderiza Poses_MovimientosBase.png con los 13 clips en una cuadrícula
         5x3 clara desde ángulos 3/4 sin solapamientos.
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector
from mathutils.kdtree import KDTree

ROOT = Path(__file__).resolve().parents[1]
OUT_DIR = ROOT / "art" / "Personajes" / "Vetto" / "MovimientosBase"
MANIFEST_PATH = OUT_DIR / "MotionManifest.json"
BLEND_PATH = OUT_DIR / "Vetto_MovimientosBase.blend"
VERIFY_PATH = OUT_DIR / "Verificacion.json"
SHEET_PATH = OUT_DIR / "Poses_MovimientosBase.png"


def sample_world_points(objs) -> list[Vector]:
    dg = bpy.context.evaluated_depsgraph_get()
    pts = []
    for o in objs:
        ev = o.evaluated_get(dg)
        mw = ev.matrix_world
        pts.extend(mw @ v.co for v in ev.data.vertices)
    return pts


def max_hausdorff_approx(ps: list[Vector], qs: list[Vector]) -> float:
    tree = KDTree(len(qs))
    for i, p in enumerate(qs):
        tree.insert(p, i)
    tree.balance()
    return max(tree.find(p)[2] for p in ps)


def main() -> None:
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    clips = manifest["clips"]
    expected_parents = manifest["parents"]

    # Recolectar referencias desde el .blend editable
    bpy.ops.wm.open_mainfile(filepath=str(BLEND_PATH))
    sc = bpy.context.scene
    rig = bpy.data.objects["Vetto"]
    pieces = [o for o in sc.objects if o.type == "MESH"]
    assert len(pieces) == 268

    targets = ["Vetto_MovimientosBase"] + list(clips.keys())
    refs: dict[str, list[list[Vector]]] = {}
    loop_errors: dict[str, float] = {}

    for name in targets:
        if name == "Vetto_MovimientosBase":
            rig.animation_data.action = None
            sc.frame_set(1)
            refs[name] = [sample_world_points(pieces)]
        else:
            info = clips[name]
            act = bpy.data.actions[name]
            rig.animation_data.action = act
            if len(act.slots):
                rig.animation_data.action_slot = act.slots[0]
            mid = info["sampleFrame"]
            end = info["frames"]
            check_frames = [1, mid, end]
            pts_list = []
            for fr in check_frames:
                sc.frame_set(fr)
                pts_list.append(sample_world_points(pieces))
            refs[name] = pts_list
            if info["looped"]:
                err = max((p - q).length for p, q in zip(pts_list[0], pts_list[-1]))
                loop_errors[name] = err
                assert err < 0.001, f"Loop no cerrado en {name}: {err}"

    # Reimportación limpia de los 14 FBX
    checks: dict[str, dict] = {}
    for name in targets:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        sc = bpy.context.scene
        sc.render.fps = manifest["fps"]

        fbx_path = (
            OUT_DIR / f"{name}.fbx"
            if name == "Vetto_MovimientosBase"
            else OUT_DIR / clips[name]["file"]
        )
        bpy.ops.wm.fbx_import(filepath=str(fbx_path), anim_offset=0)
        imp_rig = next(o for o in sc.objects if o.type == "ARMATURE")
        imp_mesh = next(o for o in sc.objects if o.type == "MESH")

        assert len(imp_mesh.data.loop_triangles) == manifest["triangles"]
        assert imp_mesh.data.uv_layers, f"Sin UVs en {name}"
        parents = {b.name: b.parent.name if b.parent else None for b in imp_rig.data.bones}
        assert parents == expected_parents, f"Jerarquía distinta en {name}"
        for v in imp_mesh.data.vertices:
            assert 1 <= len(v.groups) <= 4
            assert abs(sum(g.weight for g in v.groups) - 1.0) < 0.001
        assert any(im.size[0] == 256 for im in bpy.data.images), f"Falta paleta 256px en {name}"

        if name == "Vetto_MovimientosBase":
            fs = [1]
            all_range = range(1, 2)
        else:
            info = clips[name]
            lo, hi = imp_rig.animation_data.action.frame_range
            frame_count = int(round(hi - lo + 1))
            assert frame_count == info["frames"], f"{name}: frames {frame_count} != {info['frames']}"
            fs = [round(lo), round(lo + info["sampleFrame"] - 1), round(hi)]
            all_range = range(round(lo), round(hi) + 1)

        errors = []
        for fr, ref_pts in zip(fs, refs[name]):
            sc.frame_set(fr)
            got_pts = sample_world_points([imp_mesh])
            e = max(max_hausdorff_approx(ref_pts, got_pts), max_hausdorff_approx(got_pts, ref_pts))
            errors.append(e)

        mins = []
        maxs = []
        for fr in all_range:
            sc.frame_set(fr)
            ev = imp_mesh.evaluated_get(bpy.context.evaluated_depsgraph_get())
            co = np.empty(3 * len(ev.data.vertices), dtype=np.float32)
            ev.data.vertices.foreach_get("co", co)
            mw = np.array(ev.matrix_world)
            coords = co.reshape(-1, 3) @ mw[:3, :3].T + mw[:3, 3]
            assert np.isfinite(coords).all(), f"Coordenadas no finitas en {name} f={fr}"
            mins.append(float(coords[:, 2].min()))
            maxs.append(float(coords[:, 2].max()))

        min_floor = min(mins)
        max_err = max(errors)
        assert max_err < 0.002, f"Error de vértices excesivo en {name}: {max_err}"
        assert min_floor >= -0.02, f"Penetración de suelo en {name}: {min_floor}"

        checks[name] = {
            "frames": len(mins),
            "maxError": max_err,
            "loopError": loop_errors.get(name),
            "floor": [min_floor, max(mins)],
            "height": max(maxs),
            "bones": len(imp_rig.data.bones),
            "triangles": len(imp_mesh.data.loop_triangles),
        }
        print(f"QA {name}: err={max_err:.2e} floor={min_floor:.4f}..{max(mins):.4f}", flush=True)

    VERIFY_PATH.write_text(json.dumps(checks, indent=2), encoding="utf-8")

    # Parte B: Hoja visual de poses (cuadrícula 5x3 para los 13 clips)
    bpy.ops.wm.open_mainfile(filepath=str(BLEND_PATH))
    sc = bpy.context.scene
    rig = bpy.data.objects["Vetto"]
    sources = [o for o in sc.objects if o.type == "MESH"]

    # Ángulos elegidos para máxima legibilidad de silueta por clip
    angles = {
        "Idle_Combat": 28,
        "Walk_Stalk": 48,
        "Run_Predator": 68,
        "Strafe_Left": 15,
        "Strafe_Right": -15,
        "Dash_Burst": 72,
        "Backstep_Evade": 62,
        "Turn_Left": -48,
        "Turn_Right": 48,
        "Hit_PoiseFlinch": 32,
        "Stagger_Knee": 52,
        "Roar_Enrage": 32,
        "Death_Collapse": 68,
    }

    clip_names = list(clips.keys())
    cols = 5
    rows = 3
    cell_x = 12.0
    cell_z = 12.2

    for i, cname in enumerate(clip_names):
        info = clips[cname]
        act = bpy.data.actions[cname]
        rig.animation_data.action = act
        if len(act.slots):
            rig.animation_data.action_slot = act.slots[0]
        sc.frame_set(info["sampleFrame"])
        dg = bpy.context.evaluated_depsgraph_get()

        vs = []
        fs = []
        cs = []
        for ob in sources:
            ev = ob.evaluated_get(dg)
            base_idx = len(vs)
            vs.extend(ev.matrix_world @ v.co for v in ev.data.vertices)
            for poly in ev.data.polygons:
                fs.append([k + base_idx for k in poly.vertices])
                cs.append(ev.data.materials[poly.material_index])

        me = bpy.data.meshes.new(f"Pose_{cname}")
        me.from_pydata(vs, [], fs)
        mats = list(dict.fromkeys(cs))
        for m in mats:
            me.materials.append(m)
        for p, m in zip(me.polygons, cs):
            p.material_index = mats.index(m)

        col = i % cols
        row = i // cols
        x_pos = (col - (cols - 1) * 0.5) * cell_x
        z_pos = ((rows - 1) - row) * cell_z
        # Ajuste horizontal sutil para poses largas como Death_Collapse
        if cname == "Death_Collapse":
            x_pos += 1.6

        obj = bpy.data.objects.new(f"Pose_{cname}", me)
        sc.collection.objects.link(obj)
        obj.rotation_euler.z = math.radians(angles.get(cname, 35))
        obj.location = (x_pos, 0.0, z_pos)

    for ob in sources:
        ob.hide_render = True

    # Suelo sutil de referencia bajo cada fila (líneas finas)
    line_mat = bpy.data.materials.new("GridFloor")
    line_mat.use_nodes = True
    bsdf = next(n for n in line_mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (0.28, 0.28, 0.34, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.85
    for row in range(rows):
        z_floor = ((rows - 1) - row) * cell_z - 0.06
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, z_floor))
        bar = bpy.context.object
        bar.scale = (cols * cell_x, 0.14, 0.10)
        bar.data.materials.append(line_mat)

    # Fondo neutro claro para distinguir bien la silueta
    if sc.world is None:
        sc.world = bpy.data.worlds.new("World")
    sc.world.use_nodes = True
    bg = sc.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.93, 0.94, 0.96, 1.0)
        bg.inputs[1].default_value = 0.85

    cam_data = bpy.data.cameras.new("SheetCam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 64.0
    cam_obj = bpy.data.objects.new("SheetCam", cam_data)
    sc.collection.objects.link(cam_obj)
    sc.camera = cam_obj
    center = Vector((0.0, 0.0, 17.5))
    cam_obj.location = (0.0, -76.0, 26.0)
    cam_obj.rotation_euler = (center - cam_obj.location).to_track_quat("-Z", "Y").to_euler()

    key_data = bpy.data.lights.new("KeySun", "SUN")
    key_data.energy = 2.4
    key_data.angle = 0.25
    key_obj = bpy.data.objects.new("KeySun", key_data)
    sc.collection.objects.link(key_obj)
    key_obj.rotation_euler = (0.85, -0.45, -0.35)

    fill_data = bpy.data.lights.new("FillSun", "SUN")
    fill_data.energy = 0.9
    fill_data.angle = 0.5
    fill_obj = bpy.data.objects.new("FillSun", fill_data)
    sc.collection.objects.link(fill_obj)
    fill_obj.rotation_euler = (1.1, 0.4, 2.4)

    sc.render.engine = "CYCLES"
    sc.cycles.samples = 4
    sc.cycles.max_bounces = 1
    sc.render.resolution_x = 1800
    sc.render.resolution_y = 1080
    sc.render.resolution_percentage = 100
    sc.render.image_settings.color_mode = "RGB"
    sc.render.filepath = str(SHEET_PATH)
    bpy.ops.render.render(write_still=True)
    print(f"RENDER OK {SHEET_PATH}", flush=True)


if __name__ == "__main__":
    main()
