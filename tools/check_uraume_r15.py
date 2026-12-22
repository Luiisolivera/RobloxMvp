"""Comprueba los archivos R15 exportados de Uraume y renderiza vistas y poses reales."""
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_uraume_r15 import bpy, layout, out, Vector, pi, sin, cos, bmesh


def verify(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if path.suffix == ".blend":
        bpy.ops.wm.open_mainfile(filepath=str(path))
    elif path.suffix == ".fbx":
        bpy.ops.import_scene.fbx(filepath=str(path), use_anim=True, anim_offset=0)
    else:
        bpy.ops.import_scene.gltf(filepath=str(path), disable_bone_shape=True)
    sc = bpy.context.scene
    rig, = [o for o in sc.objects if o.type == "ARMATURE"]
    parts = [o for o in sc.objects if o.type == "MESH"]
    assert {o.name for o in parts} == {n + "_Geo" for n in layout}, f"Partes inválidas en {path.name}"
    assert len(rig.data.bones) == 17, f"Huesos inválidos en {path.name}: {len(rig.data.bones)}"
    for obj in parts:
        name = obj.name[:-4]
        assert rig.data.bones[name].parent.name == layout[name][0]
        assert obj.find_armature() == rig
        assert obj.data.uv_layers.active
        assert all(0.0 <= v <= 1.0 for uv in obj.data.uv_layers.active.data for v in uv.uv), f"UV fuera de [0,1] en {name}"
        for vertex in obj.data.vertices:
            group, = [g for g in vertex.groups if g.weight > 0.00001]
            assert group.weight > 0.999 and obj.vertex_groups[group.group].name == name
        assert any(
            n.type == "TEX_IMAGE" and n.image and tuple(n.image.size) == (1024, 1024)
            for m in obj.data.materials
            for n in m.node_tree.nodes
        )
        if path.suffix == ".blend":
            bm = bmesh.new()
            bm.from_mesh(obj.data)
            non_manifold = sum(not e.is_manifold for e in bm.edges)
            if non_manifold:
                print("Bordes", name, non_manifold)
            bm.free()
    if path.parent.name == "Animaciones":
        expected = 24 if path.stem == "Run_Female" else 40
        actual = round(rig.animation_data.action.frame_range[1] - rig.animation_data.action.frame_range[0])
        assert actual == expected, f"{path.name}: esperado {expected} frames, obtenido {actual}"
    print("OK", path.name, len(parts), sum(len(o.data.loop_triangles) for o in parts), flush=True)
    return sc, rig


def review():
    sc, rig = verify(out / "Motion/UraumeR15Motion.blend")
    cam = bpy.data.cameras.new("Review")
    camera = bpy.data.objects.new("Review", cam)
    sc.collection.objects.link(camera)
    sc.camera = camera
    cam.type = "ORTHO"
    sc.world = bpy.data.worlds.new("Studio")
    sc.world.color = (0.86, 0.88, 0.92)
    sc.display.shading.background_type = "WORLD"
    sc.display.shading.studio_light = "paint.sl"
    sc.display.shading.show_cavity = False
    sc.display.render_aa = "8"
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGB"

    # (nombre, azimut, elevación, ortho_scale, rx, ry, frame)
    views = [
        ("Front", 0.0, 0.02, 11.4, 680, 900, None),
        ("ThreeQuarter", -0.58, 0.04, 11.6, 700, 900, None),
        ("Back", pi, 0.02, 11.4, 680, 900, None),
        # Ángulo isométrico equivalente al juego (Offset 42, 58, 42 -> elevación ~44°).
        ("Isometric", -pi / 4, 0.77, 12.0, 760, 760, None),
        ("Walk_Female", -0.68, 0.08, 12.2, 760, 900, 10),
        ("Run_Female", -0.82, 0.08, 12.6, 780, 900, 6),
    ]
    for name, a, elev, w, rx, ry, frame in views:
        if name in bpy.data.actions:
            act = bpy.data.actions[name]
            rig.animation_data_create()
            rig.animation_data.action = act
            rig.animation_data.action_slot = act.slots[0]
            sc.frame_set(frame)
        else:
            if rig.animation_data:
                rig.animation_data.action = None
            for pb in rig.pose.bones:
                pb.matrix_basis.identity()
            sc.frame_set(1)
        bpy.context.view_layer.update()
        # Calcular el centro real evaluado del personaje para encuadrar perfectamente cada pose.
        deps = bpy.context.evaluated_depsgraph_get()
        pts = [
            o.evaluated_get(deps).matrix_world @ v.co
            for o in sc.objects if o.type == "MESH"
            for v in o.evaluated_get(deps).data.vertices
        ]
        lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
        hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        center = (lo + hi) * 0.5
        axis = Vector((cos(elev) * sin(a), -cos(elev) * cos(a), sin(elev)))
        camera.location = center + axis * 24
        camera.rotation_euler = (-axis).to_track_quat("-Z", "Y").to_euler()
        sc.render.resolution_x = rx
        sc.render.resolution_y = ry
        cam.ortho_scale = w
        sc.render.filepath = str(out / (name + ".png"))
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    for rel in [
        "UraumeR15.blend",
        "UraumeR15.fbx",
        "UraumeR15.glb",
        "Motion/Animaciones/Walk_Female.fbx",
        "Motion/Animaciones/Run_Female.fbx",
    ]:
        verify(out / rel)
    review()
