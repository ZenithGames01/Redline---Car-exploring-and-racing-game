"""Convert the road pack's flat highway decks without importing its raised barriers."""
import argparse
from pathlib import Path
import sys
import xml.etree.ElementTree as ET

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from import_street_packs import export


NS = {"c": "http://www.collada.org/2005/11/COLLADASchema"}
DECKS = {"loop_straight": "Highway Straight 3", "loop_link": "Highway Straight 1"}


def rows(source, stride):
    values = [float(x) for x in source.find("c:float_array", NS).text.split()]
    return [values[index:index + stride] for index in range(0, len(values), stride)]


def deck(path, name, material):
    doc = ET.parse(path)
    placement = doc.find(".//c:visual_scene/c:node/c:matrix", NS)
    values = [float(value) for value in placement.text.split()]
    local_to_world = Matrix([values[i:i + 4] for i in range(0, 16, 4)])
    model = doc.find(".//c:library_geometries/c:geometry/c:mesh", NS)
    positions, _, coordinates = model.findall("c:source", NS)
    points = [local_to_world @ Vector(pos) for pos in rows(positions, 3)]
    atlas = rows(coordinates, 2)
    polygons = model.find("c:polylist", NS)
    counts = [int(value) for value in polygons.find("c:vcount", NS).text.split()]
    indices = [int(value) for value in polygons.find("c:p", NS).text.split()]
    xys, faces, uv_faces = [], [], []
    start = 0
    for count in counts:
        corners = [indices[index:index + 3] for index in range(start, start + count * 3, 3)]
        start += count * 3
        coords = [points[index[0]] for index in corners]
        if any(abs(point.z - 15.0) > .003 for point in coords):
            continue
        faces.append(list(range(len(xys), len(xys) + count)))
        xys.extend(coords)
        uv_faces.append([atlas[index[2]] for index in corners])
    if not xys:
        raise ValueError(f"{path.name} has no flat driving deck")
    min_x, min_y = min(v.x for v in xys), min(v.y for v in xys)
    width = max(v.x for v in xys) - min_x
    length = max(v.y for v in xys) - min_y
    points = [((v.x - min_x) / width - .5, (v.y - min_y) / length - .5, 0.0) for v in xys]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(points, [], faces)
    mesh.update()
    uv = mesh.uv_layers.new()
    for face, uv_coords in zip(mesh.polygons, uv_faces):
        for index, coords in zip(face.loop_indices, uv_coords):
            uv.data[index].uv = coords
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.select_set(True)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("models", type=Path)
    parser.add_argument("atlas", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    bpy.ops.wm.read_factory_settings(use_empty=True)
    material = bpy.data.materials.new("Supplied road palette")
    material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = .88
    image = material.node_tree.nodes.new("ShaderNodeTexImage")
    image.interpolation = "Closest"
    image.image = bpy.data.images.load(str(args.atlas.resolve()))
    material.node_tree.links.new(image.outputs["Color"], shader.inputs["Base Color"])
    for name, asset in DECKS.items():
        deck(args.models / (asset + ".dae"), name, material)
    export(args.output.resolve())


if __name__ == "__main__":
    main()
