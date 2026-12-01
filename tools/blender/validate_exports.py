"""Check the committed GLB asset contract without requiring Blender."""
import json
from pathlib import Path
import struct


ROOT = Path(__file__).resolve().parents[2] / "game/assets"
CARS = ("ignition", "finch", "rook")
PARTS = ("wing_club", "wing_race", "splitter_road", "splitter_race")


def gltf_document(path):
    with path.open("rb") as stream:
        magic, version, _ = struct.unpack("<4sII", stream.read(12))
        length, chunk = struct.unpack("<I4s", stream.read(8))
        if (magic, version, chunk) != (b"glTF", 2, b"JSON"):
            raise ValueError(f"{path} must be a glTF 2.0 binary")
        return json.loads(stream.read(length))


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
        document = gltf_document(ROOT / f"vehicles/{car}_lod{level}.glb")
        nodes = {node["name"]: node for node in document["nodes"]}
        body = next(node for name, node in nodes.items() if name.startswith(f"car_{car}_body"))
        primitive = document["meshes"][body["mesh"]]["primitives"][0]
        geometry = document["accessors"][primitive["attributes"]["POSITION"]]
        width, _, length = [top - bottom for bottom, top in zip(geometry["min"], geometry["max"])]
        if not (1.7 < width < 2.1 and 3.7 < length < 4.7):
            raise ValueError(f"{car} LOD{level} is outside the car scale budget: {width:.2f} × {length:.2f}")
        budgets.append(triangle_count(document))
        if level == 0:
            front = nodes["socket_front_splitter"]["translation"]
            rear = nodes["socket_rear_wing"]["translation"]
            if not (front[2] > 1.5 and rear[2] < -1.4 and rear[1] > front[1]):
                raise ValueError(f"{car} has incorrectly oriented aero mounts")
    if not (0 < budgets[2] < budgets[1] < budgets[0] < 120000):
        raise ValueError(f"{car} has unexpected LOD budgets {budgets}")
    print(f"PASS {car} shell and sockets, LOD triangles {budgets}")


def main():
    for car in CARS:
        check_car(car)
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
