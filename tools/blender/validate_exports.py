"""Check the committed GLB asset contract without requiring Blender."""
from array import array
import json
import math
import sys
from pathlib import Path
import struct


ROOT = Path(__file__).resolve().parents[2] / "game/assets"
PARTS = ("wing_club", "wing_race", "splitter_road", "splitter_race")


def gltf_document(path):
    with path.open("rb") as stream:
        magic, version, _ = struct.unpack("<4sII", stream.read(12))
        length, chunk = struct.unpack("<I4s", stream.read(8))
        if (magic, version, chunk) != (b"glTF", 2, b"JSON"):
            raise ValueError(f"{path} must be a glTF 2.0 binary")
        return json.loads(stream.read(length))


def color_range(path, model, index):
    accessor = model["accessors"][index]
    view = model["bufferViews"][accessor["bufferView"]]
    if accessor["componentType"] != 5123 or accessor["type"] != "VEC4":
        raise ValueError(f"Unexpected baked color format for {path.name}")
    with path.open("rb") as stream:
        stream.seek(12)
        size, _ = struct.unpack("<I4s", stream.read(8))
        offset = 12 + 8 + size + 8 + view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
        stream.seek(offset)
        channels = array("H")
        channels.frombytes(stream.read(accessor["count"] * 8))
        if sys.byteorder != "little":
            channels.byteswap()
    red = channels[::4]
    return min(red) / 65535, max(red) / 65535


def triangle_count(model):
    count = 0
    for mesh in model["meshes"]:
        for primitive in mesh["primitives"]:
            if primitive.get("mode", 4) != 4:
                raise ValueError("Expected triangles")
            accessor = primitive.get("indices", primitive["attributes"]["POSITION"])
            count += model["accessors"][accessor]["count"] // 3
    return count


def check_car(car):
    budgets = []
    for level in range(3):
        path = ROOT / f"vehicles/{car}_lod{level}.glb"
        document = gltf_document(path)
        nodes = {node["name"]: node for node in document["nodes"]}
        body = next(node for name, node in nodes.items() if name.startswith(f"car_{car}_body"))
        primitive = document["meshes"][body["mesh"]]["primitives"][0]
        geometry = document["accessors"][primitive["attributes"]["POSITION"]]
        width, _, length = [top - bottom for bottom, top in zip(geometry["min"], geometry["max"])]
        if not (1.7 < width < 2.1 and 3.7 < length < 4.7):
            raise ValueError(f"{car} LOD{level} is outside the car scale budget: {width:.2f} × {length:.2f}")
        color_min, color_max = color_range(path, document, primitive["attributes"]["COLOR_0"])
        if not (.45 <= color_min < .96 and color_max > .99):
            raise ValueError(f"{path.name} has no meaningful baked occlusion")
        budgets.append(triangle_count(document))
        if level == 0:
            front = nodes["socket_front_splitter"]["translation"]
            rear = nodes["socket_rear_wing"]["translation"]
            if not (front[2] > 1.5 and rear[2] < -1.4 and rear[1] > front[1]):
                raise ValueError(f"{car} has incorrectly oriented aero mounts")
    if not (0 < budgets[2] < budgets[1] < budgets[0] < 120000):
        raise ValueError(f"{car} has unexpected LOD budgets {budgets}")
    print(f"PASS {car} shell, baked occlusion and sockets, LOD triangles {budgets}")
    check_hardware(car)


def check_hardware(car):
    path = ROOT / f"vehicles/{car}_hardware.glb"
    model = gltf_document(path)
    nodes = {node["name"]: node for node in model["nodes"]}
    for suffix, (x, z) in {"FL": (.82, 1.25), "FR": (-.82, 1.25),
                           "RL": (.82, -1.23), "RR": (-.82, -1.23)}.items():
        for component in ("wheel", "brake"):
            pivot = nodes[f"car_{car}_{component}_{suffix}"]
            if math.dist(pivot["translation"], (x, .33, z)) > .001 or not pivot["children"]:
                raise ValueError(f"{car} has an incorrect {component} pivot at {suffix}")
    hull = nodes[f"car_{car}_collision"]
    geometry = model["meshes"][hull["mesh"]]["primitives"][0]
    if model["accessors"][geometry["indices"]]["count"] != 36:
        raise ValueError(f"{car} chassis hull should have twelve triangles")
    print(f"PASS {car} hardware has four axle and brake pivots plus a collision hull")


def main():
    catalog = json.loads((ROOT.parent / "data/catalog.json").read_text())
    for car in catalog["cars"]:
        check_car(car["id"])
    for part in PARTS:
        model = gltf_document(ROOT / f"parts/{part}.glb")
        if not any(node["name"] == f"part_aero_{part}" for node in model["nodes"]):
            raise ValueError(f"{part} is missing its named primary mesh")
        count = triangle_count(model)
        if not 0 < count < 3000:
            raise ValueError(f"{part} has {count} triangles")
        print(f"PASS {part} modular export, {count} triangles")


if __name__ == "__main__":
    main()
