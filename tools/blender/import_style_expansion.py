"""Build optional tree and detailed vehicle packs from the supplied FBXs."""
import argparse
from pathlib import Path
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from import_city_style import export_mesh
from import_street_packs import bounds, export, start


TREE_VARIANTS = (65, 69, 74, 79, 85, 88, 91, 92, 93, 96, 97, 99)
WHEELS = {
    "FL": ("Object_35", "Окружность", "Цилиндр", "Окружность.001"),
    "FR": ("Object_35.003", "Окружность.006", "Цилиндр.003", "Окружность.007"),
    "RL": ("Object_35.001", "Окружность.002", "Цилиндр.001", "Окружность.003"),
    "RR": ("Object_35.002", "Окружность.004", "Цилиндр.002", "Окружность.005"),
}
BRAKES = {"FL": "Object_37", "FR": "Object_37.003", "RL": "Object_37.001",
          "RR": "Object_37.002"}


def export_trees(args):
    collection, material = start(args.trees, args.atlas, "Tree palette")
    for index, source in enumerate(TREE_VARIANTS):
        mesh = bpy.data.objects[f"{source:02}"]
        export_mesh(mesh, f"grove_{index:02}", collection, material).select_set(True)
    export(args.low / "grove.glb")


def repair_materials(directory):
    images = {path.name: path for path in directory.iterdir() if path.is_file()}
    for material in bpy.data.materials:
        if not material.use_nodes:
            continue
        nodes = material.node_tree.nodes
        shader = nodes.get("Principled BSDF")
        if shader is not None:
            color = shader.inputs["Base Color"]
            red, green, blue, alpha = color.default_value
            if green > .90 and blue > .49 and red < .05:
                color.default_value = (.035, .057, .072, alpha)
                shader.inputs["Metallic"].default_value = .18
                shader.inputs["Roughness"].default_value = .20
            elif max(red, green, blue) < .003 and not color.is_linked:
                color.default_value = (.025, .030, .041, alpha)
            elif red > .25 and green < .01 and blue > .55:
                color.default_value = (.19, .065, .32, alpha)
        for node in list(nodes):
            if node.type != "TEX_IMAGE" or node.image is None:
                continue
            image = node.image
            source = images.get(Path(image.filepath.replace("\\", "/")).name)
            if source:
                image.filepath = str(source.resolve())
                image.reload()
            elif not image.packed_file and not image.has_data:
                nodes.remove(node)


def mesh_piece(sources, name, collection, transform):
    copies = []
    bpy.ops.object.select_all(action="DESELECT")
    for source in sources:
        mesh = source.data.copy()
        mesh.transform(transform @ source.matrix_world)
        part = bpy.data.objects.new(source.name + "_export", mesh)
        collection.objects.link(part)
        part.select_set(True)
        copies.append(part)
    root = copies[0]
    bpy.context.view_layer.objects.active = root
    if len(copies) > 1:
        bpy.ops.object.join()
    root.name = name
    root.data.name = name
    return root


def export_car(args):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(args.car.resolve()))
    bpy.context.view_layer.update()
    repair_materials(args.textures)
    collection = bpy.data.collections.new("Track GT")
    bpy.context.scene.collection.children.link(collection)
    objects = bpy.data.objects
    wheel_centers = {}
    tire_sizes = {}
    for corner, parts in WHEELS.items():
        tire = objects[parts[0]]
        points = [tire.matrix_world @ vertex.co for vertex in tire.data.vertices]
        wheel_centers[corner], tire_sizes[corner] = bounds(points)
    axle = sum(wheel_centers.values(), Vector()) / 4
    ground = min(hub.z - tire_sizes[corner].z / 2 for corner, hub in wheel_centers.items())
    axle_spacing = wheel_centers["RL"].y - wheel_centers["FL"].y
    track = wheel_centers["FL"].x - wheel_centers["FR"].x
    body_scale = Matrix.Diagonal(Vector((-1.64 / track, -2.48 / axle_spacing, .49, 1)))
    removed = {"Референс", *BRAKES.values()}
    for names in WHEELS.values():
        removed.update(names)
    body = [obj for obj in bpy.context.scene.objects if obj.type == "MESH" and obj.name not in removed]
    parts = [
        mesh_piece(body, "strata", collection, body_scale @ Matrix.Translation((-axle.x, -axle.y, -ground)))
    ]
    for corner, names in WHEELS.items():
        size = tire_sizes[corner]
        wheel_scale = Matrix.Diagonal(Vector((-.26 / size.x, -.66 / size.y, .66 / size.z, 1)))
        origin = Matrix.Translation(-wheel_centers[corner])
        parts.append(mesh_piece([objects[name] for name in names], "strata_wheel_" + corner,
                                collection, wheel_scale @ origin))
        parts.append(mesh_piece([objects[BRAKES[corner]]], "strata_brake_" + corner,
                                collection, wheel_scale @ origin))
    bpy.ops.object.select_all(action="DESELECT")
    for part in parts:
        part.select_set(True)
    export(args.high / "vehicles.glb")


def main():
    parser = argparse.ArgumentParser()
    for name in ("trees", "atlas", "car", "textures", "low", "high"):
        parser.add_argument(name, type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    args.low = args.low.resolve()
    args.high = args.high.resolve()
    args.low.mkdir(parents=True, exist_ok=True)
    args.high.mkdir(parents=True, exist_ok=True)
    export_trees(args)
    export_car(args)


if __name__ == "__main__":
    main()
