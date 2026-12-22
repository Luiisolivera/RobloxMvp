"""Convierte el modelo original de Uraume a Roblox R15 con 15 piezas cerradas y pivotes estándar.
Ejecutar con Blender 5.3 en segundo plano:
  blender --background --factory-startup --python-exit-code 1 --python tools/build_uraume_r15.py
"""
import shutil
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from r6_body import *
from build_uraume import ARM_X, palette
import apply_motion_to_character as library

folder = ROOT / "art/Bosses/Uraume"
out = folder / "R15"
base = Vector((0, 0, 3.56))

# Jerarquía estándar de 15 partes R15 con pivotes en cuello, cintura, hombros, codos,
# muñecas, caderas, rodillas y tobillos.
layout = {
    "LowerTorso": ("HumanoidRootNode", "Root", (0, 0, 3.56), (0, 0, 4.22)),
    "UpperTorso": ("LowerTorso", "Waist", (0, 0, 4.22), (0, 0, 6.94)),
    "Head": ("UpperTorso", "Neck", (0, 0, 6.94), (0, 0, 9.38)),
}
for s, side in ((1, "Left"), (-1, "Right")):
    def add(name, parent, joint, x0, z0, x1, z1):
        layout[side + name] = (parent, side + joint, (x0 * s, 0, z0), (x1 * s, 0, z1))
    add("UpperArm", "UpperTorso", "Shoulder", ARM_X, 6.33, ARM_X, 5.15)
    add("LowerArm", side + "UpperArm", "Elbow", ARM_X, 5.15, ARM_X, 4.04)
    add("Hand", side + "LowerArm", "Wrist", ARM_X, 4.04, ARM_X, 3.48)
    add("UpperLeg", "LowerTorso", "Hip", 0.86, 3.56, 0.91, 1.78)
    add("LowerLeg", side + "UpperLeg", "Knee", 0.91, 1.78, 0.94, 0.94)
    add("Foot", side + "LowerLeg", "Ankle", 0.94, 0.94, 0.94, 0.14)


def tile_uv(color_name):
    """Centro UV exacto del swatch correspondiente dentro del atlas 8x8."""
    idx = list(palette).index(color_name)
    y, x = divmod(idx, 8)
    return ((x + 0.5) / 8.0, (y + 0.5) / 8.0)


def armature(name_prefix="Uraume", joints=layout, origin=base):
    arm = bpy.data.armatures.new("R15")
    rig = bpy.data.objects.new(name_prefix + "R15", arm)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    arm.display_type = "STICK"
    bpy.ops.object.mode_set(mode="EDIT")
    for name, parent, length in [("Root", None, 0.25), ("HumanoidRootNode", "Root", 0.40)]:
        bone = arm.edit_bones.new(name)
        bone.head = (0, 0, 0)
        bone.tail = (0, 0, length)
        if parent:
            bone.parent = arm.edit_bones[parent]
        bone.use_deform = False
    for name, (parent, _, p, q) in joints.items():
        bone = arm.edit_bones.new(name)
        bone.head = Vector(p) - origin
        bone.tail = Vector(q) - origin
        bone.parent = arm.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    return rig


def cap_color_for(key, piece_name):
    """Selecciona el color de tapa adecuado para cada corte horizontal."""
    if piece_name.endswith("Hand"):
        return "skin"
    if key == "Arm.L":
        return "kesa_dark"
    if key == "Arm.R":
        return "white_shade"
    if key.startswith("Leg"):
        return "hakama_dark"
    if key == "KesaUpper":
        return "kesa_dark"
    return "white_shade"


def convert():
    bpy.ops.wm.open_mainfile(filepath=str(folder / "Uraume.blend"))
    graph = bpy.context.evaluated_depsgraph_get()
    originals = list(bpy.context.scene.objects)
    source = {o.name: o.evaluated_get(graph).data.copy() for o in originals if o.type == "MESH"}
    mat = source["Torso"].materials[0]
    for obj in originals:
        bpy.data.objects.remove(obj, do_unlink=True)
    rig = armature()

    def piece(name, names, low=-10.0, high=20.0, uncut=()):
        result = bmesh.new()
        for key in names:
            bm = bmesh.new()
            bm.from_mesh(source[key])
            limits = [] if key in uncut else [(low, False), (high, True)]
            for z, top in limits:
                if z in (-10.0, 20.0):
                    continue
                cut = bmesh.ops.bisect_plane(
                    bm,
                    geom=list(bm.verts) + list(bm.edges) + list(bm.faces),
                    dist=0.00005,
                    plane_co=(0, 0, z),
                    plane_no=(0, 0, 1),
                    clear_outer=top,
                    clear_inner=not top,
                )
                borders = [
                    e for e in cut["geom_cut"]
                    if isinstance(e, bmesh.types.BMEdge) and e.is_valid and e.is_boundary
                ]
                if borders:
                    caps = bmesh.ops.holes_fill(bm, edges=borders, sides=0)["faces"]
                    uv_layer = bm.loops.layers.uv.active
                    cap_uv = tile_uv(cap_color_for(key, name))
                    for face in caps:
                        for loop in face.loops:
                            loop[uv_layer].uv = cap_uv
                    # Bisel corto para suavizar la unión visual al doblar codos, muñecas y rodillas.
                    if key.startswith(("Arm", "Leg")):
                        bmesh.ops.bevel(
                            bm,
                            geom=[e for e in borders if e.is_valid],
                            offset=0.018,
                            segments=1,
                            affect="EDGES",
                        )
            if bm.verts.layers.deform.active:
                bm.verts.layers.deform.remove(bm.verts.layers.deform.active)
            for v in bm.verts:
                v.co -= base
            temp = bpy.data.meshes.new("Cut")
            bm.to_mesh(temp)
            bm.free()
            result.from_mesh(temp)
            bpy.data.meshes.remove(temp)

        bmesh.ops.recalc_face_normals(result, faces=list(result.faces))
        mesh = bpy.data.meshes.new(name + "_Geo")
        result.to_mesh(mesh)
        result.free()
        mesh.update()
        obj = bpy.data.objects.new(name + "_Geo", mesh)
        bpy.context.scene.collection.objects.link(obj)
        obj.parent = rig
        mesh.materials.append(mat)
        obj.vertex_groups.new(name=name).add(list(range(len(mesh.vertices))), 1.0, "REPLACE")
        obj.modifiers.new("Rig", "ARMATURE").object = rig
        obj["joint"] = layout[name][1]
        print(name, len(mesh.loop_triangles), flush=True)

    piece("Head", ["Head", "Face", "Eyes", "Hair", "HairStreak"])
    piece("LowerTorso", ["KesaLower", "Torso", "KesaUpper"], high=4.23, uncut=("KesaLower",))
    piece("UpperTorso", ["Torso", "Collar", "KesaUpper", "KesaFolds"], low=4.21, uncut=("Collar", "KesaFolds"))
    for side, suffix in [("Left", ".L"), ("Right", ".R")]:
        arm = ["Arm" + suffix]
        piece(side + "UpperArm", arm, low=5.14)
        piece(side + "LowerArm", arm, 4.03, 5.16)
        piece(side + "Hand", arm, high=4.05)
        piece(side + "UpperLeg", ["Leg" + suffix], low=1.77)
        piece(side + "LowerLeg", ["Leg" + suffix], high=1.79)
        piece(side + "Foot", ["Foot" + suffix])

    for mesh in source.values():
        bpy.data.meshes.remove(mesh)

    # Conservar copia explícita del atlas junto a los archivos R15 exportados.
    if (folder / "Outfit.png").is_file():
        shutil.copy2(folder / "Outfit.png", out / "Outfit.png")

    configure()
    for area in bpy.context.screen.areas:
        if area.type == "VIEW_3D":
            area.spaces.active.region_3d.view_location = (0, 0, 1.8)
    bpy.context.view_layer.update()
    bpy.ops.wm.save_as_mainfile(filepath=str(out / "UraumeR15.blend"), compress=True)
    bpy.ops.export_scene.fbx(
        filepath=str(out / "UraumeR15.fbx"),
        axis_forward="-Z",
        axis_up="Y",
        apply_scale_options="FBX_SCALE_UNITS",
        add_leaf_bones=False,
        bake_anim=False,
        path_mode="COPY",
        embed_textures=True,
        use_triangles=True,
        use_mesh_modifiers=False,
    )
    bpy.ops.export_scene.gltf(
        filepath=str(out / "UraumeR15.glb"),
        export_format="GLB",
        export_animations=False,
    )


def retarget(rot, pos, names, rig_height):
    """Adapta las poses femeninas de la biblioteca (pose T) al R15 de Uraume (brazos bajos)."""
    mapped = {"LowerTorso": rot["Pelvis"], "UpperTorso": rot["Torso"], "Head": rot["Head"]}
    for sign, side, suffix in [(1, "Left", ".L"), (-1, "Right", ".R")]:
        bind = Quaternion((0, 1, 0), sign * pi / 2)
        mapped[side + "UpperArm"] = rot["UpperArm" + suffix] @ bind.inverted()
        for name, key in [("LowerArm", "Forearm"), ("Hand", "Hand")]:
            mapped[side + name] = bind @ rot[key + suffix] @ bind.inverted()
        for name, key in [("UpperLeg", "Thigh"), ("LowerLeg", "Shin"), ("Foot", "Foot")]:
            mapped[side + name] = rot[key + suffix]
    # Distribuir parte de la inclinación hacia LowerTorso y compensarla en los muslos.
    lean = Quaternion().slerp(mapped["UpperTorso"], 0.50)
    mapped["LowerTorso"] = mapped["LowerTorso"] @ lean
    mapped["UpperTorso"] = lean.inverted() @ mapped["UpperTorso"]
    for side in ("Left", "Right"):
        mapped[side + "UpperLeg"] = lean.inverted() @ mapped[side + "UpperLeg"]
    assert set(mapped) == set(layout)
    return mapped, pos * (rig_height / 10.0), "LowerTorso"


if __name__ == "__main__":
    assert bpy.app.background
    out.mkdir(parents=True, exist_ok=True)
    convert()
    library.map_pose_to_rig = retarget
    sys.argv = [
        sys.argv[0], "--",
        "--blend", str(out / "UraumeR15.blend"),
        "--out-dir", str(out / "Motion"),
        "--preset", "female",
        "--foot-meshes", "LeftFoot_Geo", "RightFoot_Geo",
        "--export-fbx",
        "--save-name", "UraumeR15Motion",
        "--fbx-scale", "FBX_SCALE_UNITS",
    ]
    library.main()
