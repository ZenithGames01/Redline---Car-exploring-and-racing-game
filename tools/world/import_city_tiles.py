"""Rebuild drivable city districts from the three supplied geospatial GLBs.

Install the tested offline tools in a Python 3.12 virtual environment:
    pip install DracoPy==2.2.0 numpy==2.3.5 scipy==1.17.0 shapely==2.2.0 pillow==13.0.0 scikit-image==0.26.0
Run:
    python tools/world/import_city_tiles.py --output game/assets/map_supplied <three GLBs>

Coordinates remain in source meters, Y up. Roads and inland water are indexed
triangle meshes, with glTF winding. Footprints, curbs and map centerlines use
flattened X,Z pairs. The roof outlines retain concave corners. Each building
stores its outline, base Y and height. Terrain is row-major, minus Z to plus Z,
with an aligned array of linear RGB bytes from the source terrain vertices.
The original huge surrounding ocean plane is intentionally excluded.
"""
import argparse
from collections import defaultdict
import json
from pathlib import Path
import struct

import DracoPy
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt
import shapely
from shapely.geometry import LineString, box
from shapely.geometry.polygon import orient
from skimage.morphology import skeletonize


TILES = {"22.2630_114.1840": "ridge", "22.2780_114.1750": "harbor",
         "37.8014_-122.4194": "north_beach"}
SIZE = 2600
HALF = SIZE / 2
GRID = 113
# One meter per pixel is sufficient to extract paths from narrow alleys.
PIXEL = 1.0


class Source:
    def __init__(self, path):
        raw = path.read_bytes()
        magic, version, total, json_size, kind = struct.unpack_from("<4sIII4s", raw)
        if (magic, version, total, kind) != (b"glTF", 2, len(raw), b"JSON"):
            raise ValueError(f"{path} is not a complete binary glTF 2 scene")
        self.scene = json.loads(raw[20:20 + json_size])
        self.binary = memoryview(raw)[28 + json_size:]
        # Every node's mesh is in absolute scene coordinates in these exports.
        if any(set(n) & {"translation", "rotation", "scale", "matrix"}
               for n in self.scene["nodes"]):
            raise ValueError("Unexpected transformed node; bake transforms first")
        self.nodes = {n["name"]: n["mesh"] for n in self.scene["nodes"] if "mesh" in n}

    def mesh(self, name):
        prim, = self.scene["meshes"][self.nodes[name]]["primitives"]
        view_id = prim["extensions"]["KHR_draco_mesh_compression"]["bufferView"]
        view = self.scene["bufferViews"][view_id]
        offset = view.get("byteOffset", 0)
        return DracoPy.decode(self.binary[offset:offset + view["byteLength"]].tobytes())


def flat(values, decimals=2):
    return np.around(np.asarray(values, dtype=float), decimals).ravel().tolist()


def indexed_mesh(mesh):
    vertices, index_map = np.unique(np.round(mesh.points.astype(float), 2), axis=0, return_inverse=True)
    triangles = index_map[mesh.faces]
    # Discard edge-on geometry and ensure an upward normal in Y-up space.
    points = vertices[triangles]
    normals = np.cross(points[:, 1] - points[:, 0], points[:, 2] - points[:, 0])[:, 1]
    triangles = triangles[np.abs(normals) > 0.001].copy()
    flip = normals[np.abs(normals) > 0.001] < 0
    triangles[flip] = triangles[flip][:, [0, 2, 1]]
    return {"vertices": flat(vertices), "indices": triangles.ravel().tolist()}


def terrain(mesh):
    axis_size = round(np.sqrt(len(mesh.points)))
    if (axis_size ** 2 != len(mesh.points) or (axis_size - 1) % (GRID - 1) != 0
            or not np.allclose(mesh.points[:, [0, 2]].min(axis=0), -HALF, atol=0.25)
            or not np.allclose(mesh.points[:, [0, 2]].max(axis=0), HALF, atol=0.25)):
        raise ValueError("Unexpected terrain grid dimensions")
    indices = np.rint((mesh.points[:, [0, 2]] + HALF) * (axis_size - 1) / SIZE).astype(int)
    values = np.full((axis_size, axis_size), np.nan)
    values[indices[:, 1], indices[:, 0]] = mesh.points[:, 1]
    if not np.isfinite(values).all():
        raise ValueError("Missing grid sample")
    step = (axis_size - 1) // (GRID - 1)
    colors = np.empty((axis_size, axis_size, 3), dtype=np.uint8)
    linear_rgb = np.asarray(mesh.colors[:, :3], dtype=float)
    colors[indices[:, 1], indices[:, 0]] = np.rint(np.clip(linear_rgb, 0, 1) * 255)
    return flat(values[::step, ::step]), colors[::step, ::step].ravel().tolist()


def polygons(mesh):
    """Discard vertical faces, then union the projected roofs or road strips."""
    coords = mesh.points[mesh.faces][:, :, [0, 2]].astype(float)
    delta_a, delta_b = coords[:, 1] - coords[:, 0], coords[:, 2] - coords[:, 0]
    area2 = delta_a[:, 0] * delta_b[:, 1] - delta_a[:, 1] * delta_b[:, 0]
    projected = shapely.polygons(coords[np.abs(area2) > 0.002])
    merged = shapely.union_all(projected, grid_size=0.05)
    clipped = merged.intersection(box(-HALF, -HALF, HALF, HALF))
    return [p for p in shapely.get_parts(clipped) if p.geom_type == "Polygon"]


def footprints(source):
    buildings = []
    for name in source.nodes:
        if not name.startswith("building-"):
            continue
        mesh = source.mesh(name)
        base = float(mesh.points[:, 1].min())
        height = float(mesh.points[:, 1].max()) - base
        if height < 1:
            continue
        for polygon in polygons(mesh):
            if polygon.area < 2:
                continue
            outline = orient(polygon.simplify(0.30), sign=1)
            xy = np.asarray(outline.exterior.coords)[:-1]
            if len(xy) >= 3:
                buildings.append([flat(xy), round(base, 2), round(height, 2)])
    return buildings


def centerlines(mask):
    medial = skeletonize(mask)
    rows, columns = np.where(medial)
    pixels = set(zip(rows.tolist(), columns.tolist()))
    distances = distance_transform_edt(mask)
    adjacent = defaultdict(list)
    # Ignore redundant diagonal edges at orthogonal elbows.
    for y, x in pixels:
        for dy, dx in [(0, 1), (1, -1), (1, 0), (1, 1)]:
            other = (y + dy, x + dx)
            if other not in pixels:
                continue
            if dx and dy and ((y + dy, x) in pixels or (y, x + dx) in pixels):
                continue
            adjacent[y, x].append(other)
            adjacent[other].append((y, x))

    marked = set()
    paths, widths = [], []
    ends = sorted(p for p in adjacent if len(adjacent[p]) != 2)

    def extract(start, nxt):
        path = [start]
        current = nxt
        while True:
            edge = tuple(sorted((path[-1], current)))
            if edge in marked:
                return
            marked.add(edge)
            path.append(current)
            if current == start or len(adjacent[current]) != 2:
                break
            current = next(p for p in adjacent[current] if p != path[-2])
        if len(path) < 12:
            return
        points = np.array(path)[:, ::-1] * PIXEL - HALF
        line = LineString(points).simplify(1.15)
        width = float(np.median([distances[p] for p in path])) * 2 * PIXEL
        if line.length >= 16 and width >= 2.5:
            paths.append(flat(line.coords))
            widths.append(round(width, 1))

    for point in ends:
        for neighbor in adjacent[point]:
            extract(point, neighbor)
    # Isolated roundabouts and closed paths have no endpoints.
    for point in sorted(adjacent):
        for neighbor in adjacent[point]:
            extract(point, neighbor)
    return paths, widths


def street_lines(roads):
    loops = []
    bitmap = Image.new("L", (int(SIZE / PIXEL) + 1,) * 2)
    paint = ImageDraw.Draw(bitmap)
    # Large polygons first so islands of asphalt inside another hole are retained.
    for polygon in sorted(polygons(roads), key=lambda p: p.area, reverse=True):
        poly = orient(polygon.simplify(0.38), sign=1)
        for i, ring in enumerate([poly.exterior, *poly.interiors]):
            coords = np.asarray(ring.coords)
            raster = np.rint((coords + HALF) / PIXEL).astype(int)
            paint.polygon([tuple(v) for v in raster], fill=1 if i == 0 else 0)
            if ring.length >= 14:
                loops.append(flat(coords[:-1]))
    lines, widths = centerlines(np.asarray(bitmap, dtype=bool))
    return lines, widths, loops


def tree_positions(source, tile, data):
    """Recover source canopy centers and thin them for clear, inexpensive groves."""
    mesh = source.mesh("trees")
    # A supplied crown has one center vertex on its base and one at its tip.
    # Weld the repeated XYZ face corners before measuring each shared XZ column.
    columns, ids = np.unique(mesh.points[:, [0, 2]], axis=0, return_inverse=True)
    low, high = np.full(len(columns), np.inf), np.full(len(columns), -np.inf)
    np.minimum.at(low, ids, mesh.points[:, 1])
    np.maximum.at(high, ids, mesh.points[:, 1])
    candidates = columns[(high - low >= 3.0) & (high - low < 35)].astype(float)
    bounds = np.max(np.abs(candidates), axis=1) <= HALF - 25
    candidates = candidates[bounds]
    # The places where the three district bridges and garages join the source.
    clearings = {
        "north_beach": [(-7.1, 15), (-10, 1296.3), (-1284.8, 32.6)],
        "harbor": [(-0.5, -161), (-1285.3, 110.5), (275, 1297)],
        "ridge": [(-2.1, -365.8), (353.3, -1298)]
    }
    for center in clearings[tile]:
        candidates = candidates[np.linalg.norm(candidates - center, axis=1) > 25]
    step = SIZE / (GRID - 1)
    ground = np.array(data["terrain"]).reshape((GRID, GRID))
    dz, dx = np.gradient(ground, step)
    ix, iz = np.rint((candidates + HALF) / step).astype(int).T
    candidates = candidates[(ground[iz, ix] > 1.0) & (np.hypot(dx[iz, ix], dz[iz, ix]) < 0.80)]

    def clear_of(positions, obstacles, clearance):
        if not len(obstacles):
            return positions
        query = shapely.STRtree(obstacles).query(shapely.points(positions), predicate="dwithin",
                                                 distance=clearance)
        return np.delete(positions, np.unique(query[0]), axis=0)

    # Use every pavement triangle, including alleys too narrow to be a centerline.
    # Spatial indexing preserves individual edges without a second polygon union.
    for key, clearance in [("road_mesh", 4.2), ("water_mesh", 3.5)]:
        record = data[key]
        coords = np.reshape(record["vertices"], (-1, 3))[:, [0, 2]]
        faces = np.reshape(record["indices"], (-1, 3))
        candidates = clear_of(candidates, shapely.polygons(coords[faces]), clearance)
    roofs = [shapely.Polygon(np.reshape(row[0], (-1, 2))) for row in data["buildings"]]
    candidates = clear_of(candidates, roofs, 3.8)

    # Single survey points near a street are retained. Keep woods sufficiently
    # sparse to see the road through them at speed and retain a bounded instance count.
    rng = np.random.default_rng({"north_beach": 108, "harbor": 391, "ridge": 462}[tile])
    spacing = 13.0
    limit = {"north_beach": 310, "harbor": 920, "ridge": 1500}[tile]
    cells = defaultdict(list)
    chosen = []
    for idx in rng.permutation(len(candidates)):
        p = candidates[idx]
        cx, cz = np.floor(p / spacing).astype(int)
        if any(np.dot(p - q, p - q) < spacing ** 2
               for x in range(cx - 1, cx + 2) for z in range(cz - 1, cz + 2)
               for q in cells.get((x, z), [])):
            continue
        cells[cx, cz].append(p)
        chosen.append(p)
        if len(chosen) >= limit:
            break
    return flat(chosen)


def convert(source, tile):
    road_mesh = source.mesh("roads")
    lines, widths, curbs = street_lines(road_mesh)
    heights, colors = terrain(source.mesh("terrain"))
    data = {
        "version": 1, "id": tile, "size": SIZE, "grid_size": GRID,
        "terrain": heights, "terrain_colors": colors,
        "road_mesh": indexed_mesh(road_mesh), "water_mesh": indexed_mesh(source.mesh("water")),
        "roads": lines, "widths": widths, "curbs": curbs, "buildings": footprints(source)
    }
    data["trees"] = tree_positions(source, tile, data)
    return data


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("inputs", nargs="+", type=Path)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    used = set()
    for path in args.inputs:
        matches = [tile for coordinates, tile in TILES.items() if coordinates in path.name]
        if len(matches) != 1 or matches[0] in used:
            parser.error(f"Duplicate or unrecognized tile {path.name}")
        tile = matches[0]
        used.add(tile)
        data = convert(Source(path), tile)
        dest = args.output / f"{tile}.json"
        pending = dest.with_suffix(".tmp")
        pending.write_text(json.dumps(data, separators=(",", ":"), allow_nan=False))
        pending.replace(dest)
        print(f"{tile}: {len(data['buildings'])} buildings, {len(data['roads'])} road paths, "
              f"{len(data['road_mesh']['indices']) // 3} road triangles, {len(data['trees']) // 2} trees, {dest.stat().st_size} bytes",
              flush=True)


if __name__ == "__main__":
    main()
