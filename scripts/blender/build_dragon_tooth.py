from __future__ import annotations

import json
import math
from array import array
from pathlib import Path

import bpy
from mathutils import Vector


ROOT = Path(__file__).resolve().parents[2]
OUTPUT_DIR = ROOT / "artifacts" / "models" / "dragon-tooth-v1"
BLEND_PATH = OUTPUT_DIR / "dragon-tooth-v1.blend"
FBX_PATH = OUTPUT_DIR / "dragon-tooth-v1.fbx"
OBJ_PATH = OUTPUT_DIR / "dragon-tooth-v1.obj"
PREVIEW_PATH = OUTPUT_DIR / "dragon-tooth-v1-preview.png"
ALBEDO_PATH = OUTPUT_DIR / "dragon-tooth-v1-albedo.png"
MANIFEST_PATH = OUTPUT_DIR / "dragon-tooth-v1-manifest.json"


def clear_scene() -> None:
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for datablocks in (
        bpy.data.meshes,
        bpy.data.curves,
        bpy.data.materials,
        bpy.data.cameras,
        bpy.data.lights,
    ):
        for datablock in list(datablocks):
            if datablock.users == 0:
                datablocks.remove(datablock)


def material(
    name: str,
    color: tuple[float, float, float, float],
    roughness: float,
    metallic: float = 0.0,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = color
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    return mat


def assign_material(obj: bpy.types.Object, mat: bpy.types.Material) -> None:
    obj.data.materials.append(mat)


def make_tapered_body(name: str, levels: list[tuple[float, float]]) -> bpy.types.Object:
    vertices: list[tuple[float, float, float]] = []
    for z, half_width in levels:
        vertices.extend(
            [
                (-half_width, -half_width, z),
                (half_width, -half_width, z),
                (half_width, half_width, z),
                (-half_width, half_width, z),
            ]
        )

    faces: list[tuple[int, ...]] = [(0, 3, 2, 1)]
    for ring in range(len(levels) - 1):
        a = ring * 4
        b = (ring + 1) * 4
        faces.extend(
            [
                (a, a + 1, b + 1, b),
                (a + 1, a + 2, b + 2, b + 1),
                (a + 2, a + 3, b + 3, b + 2),
                (a + 3, a, b, b + 3),
            ]
        )
    top = (len(levels) - 1) * 4
    faces.append((top, top + 1, top + 2, top + 3))

    mesh = bpy.data.meshes.new(f"{name}Mesh")
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def bevel(obj: bpy.types.Object, width: float, segments: int = 3) -> None:
    modifier = obj.modifiers.new("EdgeWear", "BEVEL")
    modifier.width = width
    modifier.segments = segments
    modifier.limit_method = "ANGLE"
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=modifier.name)


def add_cube(
    name: str,
    location: tuple[float, float, float],
    scale: tuple[float, float, float],
    mat: bpy.types.Material,
    bevel_width: float = 0.06,
) -> bpy.types.Object:
    bpy.ops.mesh.primitive_cube_add(location=location)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bevel(obj, bevel_width, 2)
    assign_material(obj, mat)
    return obj


def add_cylinder(
    name: str,
    location: tuple[float, float, float],
    radius: float,
    depth: float,
    mat: bpy.types.Material,
    rotation: tuple[float, float, float] = (0.0, 0.0, 0.0),
    vertices: int = 12,
) -> bpy.types.Object:
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=vertices,
        radius=radius,
        depth=depth,
        location=location,
        rotation=rotation,
    )
    obj = bpy.context.object
    obj.name = name
    bevel(obj, 0.025, 2)
    assign_material(obj, mat)
    return obj


def add_chip(
    body: bpy.types.Object,
    name: str,
    location: tuple[float, float, float],
    scale: tuple[float, float, float],
) -> None:
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=1.0, location=location)
    cutter = bpy.context.object
    cutter.name = name
    cutter.scale = scale
    cutter.rotation_euler = (
        math.radians(13.0),
        math.radians(-9.0),
        math.radians(21.0),
    )
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    modifier = body.modifiers.new(name, "BOOLEAN")
    modifier.operation = "DIFFERENCE"
    modifier.solver = "EXACT"
    modifier.object = cutter
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    bpy.data.objects.remove(cutter, do_unlink=True)


def add_hazard_panel(
    face: str,
    center: tuple[float, float, float],
    yaw_degrees: float,
    yellow: bpy.types.Material,
    black: bpy.types.Material,
) -> list[bpy.types.Object]:
    panel = add_cube(
        f"{face}_HazardBacking",
        center,
        (1.22, 0.055, 0.43),
        black,
        0.035,
    )
    panel.rotation_euler.z = math.radians(yaw_degrees)
    stripes: list[bpy.types.Object] = [panel]
    for index, offset in enumerate((-0.84, -0.28, 0.28, 0.84)):
        if yaw_degrees == 0.0:
            location = (center[0] + offset, center[1] - 0.062, center[2])
        else:
            location = (center[0] + 0.062, center[1] + offset, center[2])
        stripe = add_cube(
            f"{face}_YellowStripe{index + 1}",
            location,
            (0.18, 0.035, 0.34),
            yellow,
            0.025,
        )
        stripe.rotation_euler.z = math.radians(yaw_degrees - 18.0)
        stripes.append(stripe)
    return stripes


def join_export_objects(objects: list[bpy.types.Object]) -> bpy.types.Object:
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    joined = bpy.context.object
    joined.name = "DragonTooth_AntiTankObstacle"
    return joined


def convert_materials_to_atlas(obj: bpy.types.Object) -> bpy.types.Material:
    source_materials = [
        slot.material for slot in obj.material_slots if slot.material is not None
    ]
    if len(source_materials) != 6:
        raise RuntimeError(
            f"Expected six authored material slots before atlas conversion, got {len(source_materials)}"
        )

    columns = 3
    rows = 2
    cell_size = 256
    width = columns * cell_size
    height = rows * cell_size
    pixels = array("f", [0.0]) * (width * height * 4)

    for material_index, source in enumerate(source_materials):
        column = material_index % columns
        row = material_index // columns
        color = source.diffuse_color
        for y in range(row * cell_size, (row + 1) * cell_size):
            row_start = (y * width + column * cell_size) * 4
            for x in range(cell_size):
                pixel = row_start + x * 4
                pixels[pixel] = color[0]
                pixels[pixel + 1] = color[1]
                pixels[pixel + 2] = color[2]
                pixels[pixel + 3] = 1.0

    image = bpy.data.images.new("DragonTooth_Albedo", width=width, height=height, alpha=True)
    image.colorspace_settings.name = "sRGB"
    image.pixels.foreach_set(pixels)
    image.filepath_raw = str(ALBEDO_PATH)
    image.file_format = "PNG"
    image.save()

    mesh = obj.data
    while mesh.uv_layers:
        mesh.uv_layers.remove(mesh.uv_layers[0])
    uv_layer = mesh.uv_layers.new(name="DragonToothUV")
    mesh.uv_layers.active = uv_layer
    uv_layer.active_render = True
    for polygon in mesh.polygons:
        material_index = polygon.material_index
        column = material_index % columns
        row = material_index // columns
        center = ((column + 0.5) / columns, (row + 0.5) / rows)
        for loop_index in polygon.loop_indices:
            uv_layer.data[loop_index].uv = center
        polygon.material_index = 0

    atlas = bpy.data.materials.new("DragonTooth_Atlas")
    atlas.diffuse_color = (1.0, 1.0, 1.0, 1.0)
    atlas.use_nodes = True
    nodes = atlas.node_tree.nodes
    links = atlas.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    texture = nodes.new("ShaderNodeTexImage")
    texture.name = "RobloxAlbedo"
    texture.label = "Roblox albedo atlas"
    texture.image = image
    texture.interpolation = "Closest"
    links.new(texture.outputs["Color"], bsdf.inputs["Base Color"])
    links.new(texture.outputs["Alpha"], bsdf.inputs["Alpha"])
    bsdf.inputs["Roughness"].default_value = 0.62
    bsdf.inputs["Metallic"].default_value = 0.08

    mesh.materials.clear()
    mesh.materials.append(atlas)
    return atlas


def setup_preview(asset: bpy.types.Object, ground_mat: bpy.types.Material) -> None:
    add_cube("PreviewGround", (0.0, 0.0, -0.2), (10.0, 10.0, 0.2), ground_mat, 0.03)

    bpy.ops.object.light_add(type="AREA", location=(4.5, -5.5, 9.0))
    key = bpy.context.object
    key.name = "KeyLight"
    key.data.energy = 1350.0
    key.data.shape = "DISK"
    key.data.size = 5.0
    key.rotation_euler = (math.radians(24.0), 0.0, math.radians(38.0))

    bpy.ops.object.light_add(type="AREA", location=(-4.0, 2.0, 5.0))
    fill = bpy.context.object
    fill.name = "FillLight"
    fill.data.energy = 700.0
    fill.data.color = (0.32, 0.48, 1.0)
    fill.data.size = 4.0

    bpy.ops.object.light_add(type="AREA", location=(0.0, 5.0, 7.5))
    rim = bpy.context.object
    rim.name = "RimLight"
    rim.data.energy = 950.0
    rim.data.color = (1.0, 0.24, 0.08)
    rim.data.size = 3.0

    bpy.ops.object.camera_add(location=(12.8, -15.3, 8.8))
    camera = bpy.context.object
    camera.name = "PreviewCamera"
    direction = Vector((0.0, 0.0, 3.3)) - camera.location
    camera.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    camera.data.lens = 56.0
    bpy.context.scene.camera = camera

    world = bpy.context.scene.world
    world.use_nodes = True
    background = world.node_tree.nodes.get("Background")
    background.inputs["Color"].default_value = (0.006, 0.012, 0.025, 1.0)
    background.inputs["Strength"].default_value = 0.23

    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 960
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = str(PREVIEW_PATH)
    scene.render.film_transparent = False
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.look = "AgX - Medium High Contrast"

    asset["RobloxScaleStuds"] = "5.0 x 5.0 x 7.6"
    asset["CollisionHint"] = "Use one simplified 5 x 5 x 7 invisible collision hull"
    asset["ImportPivot"] = "Bottom center at world origin"


def mesh_statistics(obj: bpy.types.Object) -> dict[str, object]:
    mesh = obj.data
    loop_triangles = mesh.loop_triangles
    if not loop_triangles:
        mesh.calc_loop_triangles()
    dimensions = [round(value, 4) for value in obj.dimensions]
    bounds = [
        [round(value, 4) for value in corner]
        for corner in (obj.bound_box[0], obj.bound_box[6])
    ]
    return {
        "object": obj.name,
        "vertices": len(mesh.vertices),
        "edges": len(mesh.edges),
        "polygons": len(mesh.polygons),
        "triangles": len(mesh.loop_triangles),
        "materialSlots": [
            slot.material.name if slot.material is not None else "<empty>"
            for slot in obj.material_slots
        ],
        "dimensions": dimensions,
        "localBounds": bounds,
    }


def main() -> None:
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    clear_scene()

    concrete = material("Concrete_Warm", (0.34, 0.31, 0.27, 1.0), 0.88)
    concrete_dark = material("Concrete_Chip", (0.12, 0.105, 0.085, 1.0), 0.96)
    steel = material("Steel_Exposed", (0.055, 0.07, 0.085, 1.0), 0.34, 0.82)
    rust = material("Steel_Rust", (0.32, 0.085, 0.025, 1.0), 0.72, 0.3)
    hazard_yellow = material("Hazard_Yellow", (1.0, 0.48, 0.015, 1.0), 0.38, 0.12)
    hazard_black = material("Hazard_Black", (0.012, 0.016, 0.022, 1.0), 0.4, 0.34)
    ground = material("Preview_Ground", (0.028, 0.035, 0.044, 1.0), 0.78)

    body = make_tapered_body(
        "ConcreteBody",
        [
            (0.0, 2.5),
            (0.42, 2.5),
            (0.78, 2.18),
            (5.75, 0.82),
            (6.78, 0.48),
            (7.02, 0.34),
        ],
    )
    bevel(body, 0.12, 3)
    assign_material(body, concrete)

    add_chip(body, "TopImpactChip", (0.33, -0.25, 6.95), (0.56, 0.45, 0.42))
    add_chip(body, "FrontCornerChip", (-1.95, -2.25, 1.15), (0.55, 0.7, 0.66))
    add_chip(body, "SideImpactChip", (1.42, -1.54, 3.4), (0.43, 0.55, 0.48))

    export_objects: list[bpy.types.Object] = [body]

    chip_inset = add_cube(
        "DarkChipInset",
        (1.27, -1.32, 3.38),
        (0.30, 0.12, 0.25),
        concrete_dark,
        0.08,
    )
    chip_inset.rotation_euler = (math.radians(5), math.radians(-18), math.radians(-9))
    export_objects.append(chip_inset)

    for index, (x, y, z, tilt) in enumerate(
        [
            (0.18, -0.16, 7.17, -12.0),
            (0.47, -0.06, 7.08, 18.0),
            (1.46, -1.48, 3.45, 71.0),
        ]
    ):
        rebar = add_cylinder(
            f"ExposedRebar{index + 1}",
            (x, y, z),
            0.075,
            0.78 if index < 2 else 0.62,
            steel if index != 1 else rust,
            (math.radians(tilt), math.radians(9.0), 0.0),
            10,
        )
        export_objects.append(rebar)

    for x, y in ((-1.62, -1.62), (1.62, -1.62), (-1.62, 1.62), (1.62, 1.62)):
        anchor = add_cylinder(
            f"BaseAnchor_{x}_{y}",
            (x, y, 0.47),
            0.14,
            0.22,
            steel,
            (math.radians(90), 0.0, 0.0),
            12,
        )
        export_objects.append(anchor)

    export_objects.extend(
        add_hazard_panel(
            "Front",
            (0.0, -1.98, 2.05),
            0.0,
            hazard_yellow,
            hazard_black,
        )
    )
    export_objects.extend(
        add_hazard_panel(
            "Right",
            (1.98, 0.0, 2.05),
            90.0,
            hazard_yellow,
            hazard_black,
        )
    )

    joined = join_export_objects(export_objects)
    joined.location.z = 0.0
    bpy.context.view_layer.objects.active = joined
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bpy.ops.object.material_slot_remove_unused()
    convert_materials_to_atlas(joined)

    setup_preview(joined, ground)

    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND_PATH))

    bpy.ops.object.select_all(action="DESELECT")
    joined.select_set(True)
    bpy.context.view_layer.objects.active = joined

    bpy.ops.export_scene.fbx(
        filepath=str(FBX_PATH),
        use_selection=True,
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_UNITS",
        axis_forward="-Z",
        axis_up="Y",
        use_mesh_modifiers=True,
        mesh_smooth_type="FACE",
        path_mode="RELATIVE",
        embed_textures=False,
        add_leaf_bones=False,
        bake_anim=False,
    )
    bpy.ops.wm.obj_export(
        filepath=str(OBJ_PATH),
        export_selected_objects=True,
        forward_axis="NEGATIVE_Z",
        up_axis="Y",
        export_materials=True,
    )

    bpy.ops.render.render(write_still=True)

    stats = mesh_statistics(joined)
    manifest = {
        "asset": "Dragon Tooth Anti-Tank Obstacle v1",
        "purpose": "Representative custom Roblox battlefield environment mesh",
        "scaleStuds": [5.0, 5.0, 7.6],
        "pivot": "bottom-center",
        "files": {
            "blend": BLEND_PATH.name,
            "fbx": FBX_PATH.name,
            "obj": OBJ_PATH.name,
            "preview": PREVIEW_PATH.name,
            "albedo": ALBEDO_PATH.name,
        },
        "geometry": stats,
        "robloxImport": {
            "recommendedCollisionFidelity": "Box or Hull",
            "recommendedRenderFidelity": "Automatic",
            "uploadRequired": True,
            "textureStrategy": "Single UV atlas; import the adjacent albedo PNG with the FBX",
            "targetLayoutObjects": [
                "LeftHedgehogBeamA",
                "LeftHedgehogBeamB",
                "RightHedgehogBeamA",
                "RightHedgehogBeamB",
            ],
        },
    }
    MANIFEST_PATH.write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    print("DRAGON_TOOTH_BUILD_OK")
    print(json.dumps(stats, separators=(",", ":")))


if __name__ == "__main__":
    main()
