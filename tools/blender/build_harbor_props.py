"""Export Harbor City's cargo gantry and lamp from a meter-scale Blender source."""
import math
from pathlib import Path
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_prototype import ROOT, box, material


def beam(name, start, end, width, finish):
    start, end = Vector(start), Vector(end)
    axis = end - start
    item = box(name, (start + end) * .5, (width, width, axis.length), finish, 0)
    item.rotation_euler = axis.to_track_quat("Z", "Y").to_euler()
    return item


def crane():
    paint = material("Gantry ochre", (.64, .37, .12), .22, .55)
    steel = material("Blue grey steel", (.071, .098, .126), .55, .41)
    cabin = material("Cabin glass", (.042, .14, .17), .44, .29)
    for side in (-1, 1):
        z = side * 6.0
        for x in (-7.0, 7.0):
            beam("Leg", (x, z, 0), (x, z, 27.0), 1.08, paint)
            beam("Leg brace", (x, z, 9), (x * .45, z, 21), .38, steel)
            box("Foot", (x, z, .60), (2.7, 2.42, 1.2), steel, 0)
        for height in (24.2, 27.4):
            beam("Jib chord", (-38, z, height), (23, z, height), .64, paint)
        for index in range(10):
            x = -37 + index * 6.0
            beam("Jib upright", (x, z, 24.2), (x, z, 27.4), .35, steel)
            beam("Jib diagonal", (x, z, 24.2), (x + 5.9, z, 27.4), .27, paint)
    for index in range(9):
        x = -33 + index * 6.7
        beam("Cross tie", (x, -6, 24.2), (x, 6, 24.2), .38, steel)
    beam("Hoist", (-27, 0.6, 24.2), (-27, 0.6, 12.8), .20, steel)
    box("Spreader", (-27, 0.6, 12.6), (4.6, 1.93, .36), paint, 0)
    box("Operator cabin", (-14, -6, 22.5), (3.4, 2.39, 2.66), steel, 0)
    box("Cabin windows", (-14.05, -7.22, 22.87), (2.9, .09, 1.15), cabin, 0)


def street_lamp():
    steel = material("Light pole steel", (.11, .16, .22), .29, .64)
    lamp = material("Street lamp lens", (.92, .68, .37), emission=1.22)
    base = material("Light base", (.27, .31, .32), .13, .76)
    beam("Pole", (0, 0, .54), (0, 0, 6.1), .15, steel)
    beam("Arm", (0, 0, 5.96), (.95, 0, 6.16), .105, steel)
    box("Foot", (0, 0, .26), (.33, .33, .52), base, .031)
    housing = box("Housing", (.98, 0, 6.13), (.75, .36, .20), steel, .043)
    housing.rotation_euler.y = math.radians(-6)
    box("Lens", (1, 0, 6.022), (.58, .29, .039), lamp, .012)


def export(name, build, location):
    previous = set(bpy.context.scene.objects)
    build()
    objects = [obj for obj in bpy.context.scene.objects if obj not in previous]
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.join()
    merged = bpy.context.object
    merged.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.export_scene.gltf(
        filepath=str(ROOT / "game/assets/coast" / f"{name}.glb"), export_format="GLB",
        use_selection=True, export_apply=True,
    )
    merged.location = location


def main():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    bpy.context.scene.unit_settings.system = "METRIC"
    bpy.context.preferences.filepaths.save_version = 0
    export("cargo_gantry", crane, (0, 0, 0))
    export("street_lamp", street_lamp, (33, -15, 0))
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / "art/blender/harbor_props.blend"))


if __name__ == "__main__":
    main()
