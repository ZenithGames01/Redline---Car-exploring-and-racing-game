"""Convert the supplied house and car sets to REDLINE's optional Low Poly packs."""

import argparse
from collections import defaultdict
from math import pi
from pathlib import Path
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))

from import_city_style import export_mesh


# Signs give the source direction of the hood along Blender's Y axis.
PLAYER_CARS = {
    "ignition": ("Object563", -1, (1.92, 4.36, 1.30)),
    "finch": ("Object557", -1, (1.86, 3.95, 1.48)),
    "rook": ("Object554", -1, (1.96, 4.52, 1.44)),
    "vesper": ("Object568", -1, (1.92, 4.10, 1.23)),
}
TRAFFIC_CARS = ("Object564", "Object565", "Object566", "Object567")
PARKED_CARS = (
    "Object569", "Object570",
    "Object545", "Object546", "Object547", "Object548", "Object549", "Object550",
    "Object551", "Object552",
)


def start(fbx, atlas, label):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(fbx.resolve()))
    bpy.ops.object.select_all(action="DESELECT")
    material = bpy.data.materials.new(label)
    material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = 0.90
    image = material.node_tree.nodes.new("ShaderNodeTexImage")
    image.image = bpy.data.images.load(str(atlas.resolve()))
    material.node_tree.links.new(image.outputs["Color"], shader.inputs["Base Color"])
    collection = bpy.data.collections.new(label)
    bpy.context.scene.collection.children.link(collection)
    return collection, material


def bounds(points):
    minimum = Vector(min(v[i] for v in points) for i in range(3))
    maximum = Vector(max(v[i] for v in points) for i in range(3))
    return (minimum + maximum) * 0.5, maximum - minimum


def components(mesh):
    parent = list(range(len(mesh.vertices)))

    def root(index):
        while index != parent[index]:
            parent[index] = parent[parent[index]]
            index = parent[index]
        return index

    for edge in mesh.edges:
        a, b = edge.vertices
        parent[root(a)] = root(b)
    groups = defaultdict(list)
    for index in range(len(parent)):
        groups[root(index)].append(index)
    return list(groups.values())


def make_piece(name, mesh, mapped, material, collection):
    faces = [p for p in mesh.polygons if all(index in mapped for index in p.vertices)]
    indices = {old: new for new, old in enumerate(mapped)}
    copy = bpy.data.meshes.new(name)
    copy.from_pydata(list(mapped.values()), [], [
        [indices[index] for index in face.vertices] for face in faces
    ])
    copy.update()
    copy.materials.append(material)
    uv = copy.uv_layers.new(name="Atlas")
    source_uv = mesh.uv_layers.active.data
    for source, target in zip(faces, copy.polygons):
        for from_loop, to_loop in zip(source.loop_indices, target.loop_indices):
            uv.data[to_loop].uv = source_uv[from_loop].uv
    item = bpy.data.objects.new(name, copy)
    collection.objects.link(item)
    item.select_set(True)


def playable(name, source, facing, dimensions, material, collection):
    mesh = source.data
    original = [source.matrix_world @ v.co for v in mesh.vertices]
    points = [Vector((p.x * facing, p.y * facing, p.z)) for p in original]
    grouped = [(indices, *bounds([points[i] for i in indices]))
               for indices in components(mesh)]
    tires = [(indices, center, size) for indices, center, size in grouped
             if 0.57 < size.y < 0.90 and 0.57 < size.z < 0.90
             and 0.18 < size.x < 0.40 and abs(size.y - size.z) < 0.06]
    if len(tires) != 4:
        raise ValueError(f"{source.name} should have four separate tire meshes, found {len(tires)}")
    center, extent = bounds(points)
    axle = sum((c for _, c, _ in tires), Vector()) * 0.25
    wheelbase = max(c.y for _, c, _ in tires) - min(c.y for _, c, _ in tires)
    track = max(c.x for _, c, _ in tires) - min(c.x for _, c, _ in tires)
    ground = center.z - extent.z * 0.5
    body_indices = set(range(len(points)))
    wheel_roots = {
        token: (x, y) for token, x, y in
        [("FL", -1, 1), ("FR", 1, 1), ("RL", -1, -1), ("RR", 1, -1)]
    }
    for token, (side, front) in wheel_roots.items():
        _, hub, size = next(t for t in tires
                            if (t[1].x - axle.x) * side > 0 and (t[1].y - axle.y) * front > 0)
        wheel_parts = [group for group, c, extent in grouped
                       if abs(c.x - hub.x) < 0.24 and abs(c.y - hub.y) < 0.12
                       and abs(c.z - hub.z) < 0.10 and extent.y <= size.y + 0.02
                       and extent.z <= size.z + 0.02]
        mapped = {}
        for group in wheel_parts:
            for i in group:
                p = points[i] - hub
                mapped[i] = Vector((p.x * 0.235 / size.x, p.y * 0.66 / size.y, p.z * 0.66 / size.z))
            body_indices.difference_update(group)
        make_piece(f"{name}_wheel_{token}", mesh, mapped, material, collection)

    width, length, height = dimensions
    mapped = {}
    for i in sorted(body_indices):
        p = points[i]
        x = (p.x - axle.x) * 1.64 / track
        y = (p.y - axle.y) * 2.48 / wheelbase
        mapped[i] = Vector((max(-width / 2, min(width / 2, x)),
                            max(-length / 2, min(length / 2, y)),
                            (p.z - ground) * height / extent.z))
    make_piece(name, mesh, mapped, material, collection)


def export(path):
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB",
                              use_selection=True, export_cameras=False, export_lights=False)


def main():
    parser = argparse.ArgumentParser()
    for name in ["cars", "car_atlas", "houses", "house_atlas", "output"]:
        parser.add_argument(name, type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)

    pack, material = start(args.houses, args.house_atlas, "Residential palette")
    for index in range(1, 21):
        name = f"house_{index}"
        source = bpy.data.objects[name]
        source.name = f"source_{name}"
        export_mesh(source, name, pack, material).select_set(True)
    export(out / "houses.glb")

    pack, material = start(args.cars, args.car_atlas, "Vehicle palette")
    for name, (source, facing, dimensions) in PLAYER_CARS.items():
        playable(name, bpy.data.objects[source], facing, dimensions, material, pack)
    for index, name in enumerate(TRAFFIC_CARS + PARKED_CARS):
        item = export_mesh(bpy.data.objects[name], f"street_{index}", pack, material)
        if name in TRAFFIC_CARS:
            # The traffic body faces Blender's +Y, which exports as Godot's -Z.
            item.data.transform(Matrix.Rotation(pi, 4, "Z"))
        item.select_set(True)
    export(out / "street_vehicles.glb")


if __name__ == "__main__":
    main()
