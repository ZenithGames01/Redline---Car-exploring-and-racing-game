"""Extract an explicit scenery selection from the supplied city FBX."""

import argparse
from pathlib import Path
import sys

import bpy
from mathutils import Vector


# Exact FBX object names. Importing the whole city would include the vehicles and houses.
MODELS = {
    "harbor_tower": "skyscraper_b.001",
    "quay_tower": "skyscraper_c.001",
    "warehouse": "factorybuilding_a",
    "processing_plant": "factorybuilding_b",
    "industrial_frame": "factorystructure_a",
    "market": "supermarket_b",
    "tree": "tree.001",
    "bench": "bench_b002_Mesh.001",
    "crate": "cratebox_a001_Mesh.001",
    "fence": "fence_g001_Mesh.001",
}


def export_mesh(source, name, collection, material):
    mesh = source.data.copy()
    mesh.transform(source.matrix_world)
    vertices = [vertex.co for vertex in mesh.vertices]
    minimum = Vector(min(vertex[axis] for vertex in vertices) for axis in range(3))
    maximum = Vector(max(vertex[axis] for vertex in vertices) for axis in range(3))
    extents = maximum - minimum
    center = (maximum + minimum) * 0.5
    center.z = minimum.z
    for vertex in mesh.vertices:
        position = vertex.co - center
        vertex.co = Vector(position[axis] / extents[axis] for axis in range(3))
    for face in mesh.polygons:
        face.use_smooth = False
        face.material_index = 0
    mesh.materials.clear()
    mesh.materials.append(material)
    mesh.update()
    node = bpy.data.objects.new(name, mesh)
    collection.objects.link(node)
    return node


def main():
    arguments = argparse.ArgumentParser()
    arguments.add_argument("city_fbx", type=Path)
    arguments.add_argument("atlas_jpg", type=Path)
    arguments.add_argument("forest_exr", type=Path)
    arguments.add_argument("output", type=Path)
    args = arguments.parse_args(sys.argv[sys.argv.index("--") + 1:])
    args.output.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(args.city_fbx.resolve()))
    bpy.ops.object.select_all(action="DESELECT")
    material = bpy.data.materials.new("City palette")
    material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = 0.92
    atlas = material.node_tree.nodes.new("ShaderNodeTexImage")
    atlas.image = bpy.data.images.load(str(args.atlas_jpg.resolve()))
    material.node_tree.links.new(atlas.outputs["Color"], shader.inputs["Base Color"])
    scenery = bpy.data.collections.new("Low Poly Scenery")
    bpy.context.scene.collection.children.link(scenery)
    for name, source in MODELS.items():
        export_mesh(bpy.data.objects[source], name, scenery, material).select_set(True)
    output = args.output.resolve()
    bpy.ops.export_scene.gltf(filepath=str(output / "scenery.glb"), export_format="GLB",
                              use_selection=True, export_cameras=False, export_lights=False)
    panorama = bpy.data.images.load(str(args.forest_exr.resolve()))
    settings = bpy.context.scene.render.image_settings
    settings.file_format = "OPEN_EXR"
    settings.color_mode = "RGB"
    settings.color_depth = "16"
    settings.exr_codec = "ZIP"
    panorama.save_render(str(output / "forest.exr"))


if __name__ == "__main__":
    main()
