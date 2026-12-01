"""Build the Phase 1 placeholder coupe in meters with Blender -Y forward."""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector


ROOT = Path(__file__).resolve().parents[2]


def material(name, color, metallic=0.0, roughness=0.45, emission=0.0):
    result = bpy.data.materials.new(name)
    result.diffuse_color = (*color, 1)
    result.use_nodes = True
    shader = result.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Emission Color"].default_value = (*color, 1)
    shader.inputs["Emission Strength"].default_value = emission
    return result


def loft(name, sections, paint):
    vertices = []
    for length, width, bottom, shoulder, crown in sections:
        vertices.extend([
            (-width * .86, length, bottom),
            (-width, length, shoulder),
            (-width * .82, length, crown),
            (width * .82, length, crown),
            (width, length, shoulder),
            (width * .86, length, bottom),
        ])
    faces = [tuple(range(6))]
    for index in range(len(sections) - 1):
        for corner in range(6):
            current = index * 6 + corner
            following = index * 6 + (corner + 1) % 6
            faces.append((current, current + 6, following + 6, following))
    end = (len(sections) - 1) * 6
    faces.append(tuple(end + index for index in reversed(range(6))))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], [tuple(reversed(face)) for face in faces])
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(paint)
    return obj


def box(name, position, size, paint, bevel=0.02):
    bpy.ops.mesh.primitive_cube_add(size=1, location=position)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0:
        modifier = obj.modifiers.new("Edge radius", "BEVEL")
        modifier.width = bevel
        modifier.segments = 2
        obj.modifiers.new("Face normals", "WEIGHTED_NORMAL")
    obj.data.materials.append(paint)
    return obj


def build_body():
    paint = material("Vermilion clearcoat", (.58, .035, .025), .46, .29)
    paint.node_tree.nodes.get("Principled BSDF").inputs["Coat Weight"].default_value = 0.63
    trim = material("Graphite composite", (.023, .029, .04), .16)
    glass = material("Smoked blue glass", (.035, .067, .097), .64, .18)
    white = material("Ice white lamps", (.70, .91, 1.0), emission=2.2)
    red = material("Red lamps", (1, .037, .015), emission=2)
    silver = material("Brushed alloy", (.38, .42, .47), .74)
    loft("car_ignition_body", [
        (-2.18, .79, .43, .66, .76),
        (-1.68, .94, .47, .73, .84),
        (-.82, .95, .48, .75, .89),
        (.38, .95, .49, .76, .87),
        (1.55, .95, .47, .78, .88),
        (2.09, .86, .47, .74, .79),
    ], paint)
    loft("car_ignition_cabin", [
        (-.88, .67, .85, .89, .91),
        (-.36, .66, .86, 1.19, 1.29),
        (.42, .64, .86, 1.20, 1.32),
        (1.26, .67, .85, .91, .95),
    ], glass)
    loft("car_ignition_roof", [
        (-.37, .57, 1.25, 1.28, 1.30),
        (-.20, .62, 1.28, 1.32, 1.34),
        (.41, .61, 1.29, 1.33, 1.35),
        (.57, .55, 1.24, 1.26, 1.28),
    ], paint)
    box("car_ignition_grille", (0, -2.174, .58), (.86, .08, .14), trim)
    box("car_ignition_splitter", (0, -2.02, .42), (1.65, .42, .08), trim)
    box("car_ignition_diffuser", (0, 1.95, .43), (1.60, .32, .12), trim)
    box("car_ignition_deck_spoiler", (0, 1.88, .83), (1.62, .25, .09), trim)
    for side in (-1, 1):
        box(f"headlight_{side}", (.59 * side, -2.168, .689), (.29, .059, .071), white)
        box(f"taillight_{side}", (.60 * side, 2.075, .73), (.32, .076, .074), red)
        box(f"mirror_{side}", (.79 * side, -.40, 1.04), (.24, .19, .10), trim)
        box(f"sill_{side}", (.86 * side, .02, .445), (.13, 1.43, .11), trim)
        box(f"exhaust_{side}", (.63 * side, 2.11, .47), (.16, .22, .082), silver)
    return trim, silver


def preview(output, trim, silver):
    for x in (-.82, .82):
        for y in (-1.25, 1.23):
            bpy.ops.mesh.primitive_cylinder_add(
                vertices=32, radius=.33, depth=.24, location=(x, y, .33),
                rotation=(0, math.pi / 2, 0),
            )
            bpy.context.object.data.materials.append(trim)
            bpy.ops.mesh.primitive_cylinder_add(
                vertices=24, radius=.22, depth=.245, location=(x, y, .33),
                rotation=(0, math.pi / 2, 0),
            )
            bpy.context.object.data.materials.append(silver)
    concrete = material("Studio", (.095, .11, .15))
    box("Studio floor", (0, 0, -.12), (200, 200, .2), concrete, 0)
    bpy.ops.object.camera_add(location=(6.2, -8.0, 4.5))
    camera = bpy.context.object
    camera.rotation_euler = (Vector((0, 0, .55)) - camera.location).to_track_quat("-Z", "Y").to_euler()
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = 6.5
    scene = bpy.context.scene
    scene.camera = camera
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 32
    scene.cycles.use_denoising = False
    scene.render.resolution_x = 1080
    scene.render.resolution_y = 720
    scene.render.resolution_percentage = 100
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs[0].default_value = (.21, .28, .42, 1)
    for pos, energy, color, size in [
        ((0, -4, 5), 1250, (1.0, .78, .63), 6.0),
        ((-3, 4, 4), 1700, (.45, .71, 1.0), 5.0),
        ((5, 1, 3), 560, (1.0, .36, .21), 4.0),
    ]:
        bpy.ops.object.light_add(type="AREA", location=pos)
        light = bpy.context.object
        light.rotation_euler = (-light.location).to_track_quat("-Z", "Y").to_euler()
        light.data.energy = energy
        light.data.color = color
        light.data.shape = "DISK"
        light.data.size = size
    scene.render.filepath = str(output)
    bpy.ops.render.render(write_still=True)


def main():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    trim, silver = build_body()
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / "art/blender/ignition_prototype.blend"))
    bpy.ops.export_scene.gltf(
        filepath=str(ROOT / "game/assets/ignition_prototype.glb"), export_format="GLB",
    )
    if "--preview" in sys.argv:
        preview(Path(sys.argv[sys.argv.index("--preview") + 1]).resolve(), trim, silver)


if __name__ == "__main__":
    main()
