"""Generate REDLINE's modular Blender cars, LOD exports and studio previews."""
import argparse
import math
from pathlib import Path
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from bake_occlusion import bake
from build_prototype import ROOT, box, loft, material


# Each section is Y, half width, beltline height, hood/deck height.
DESIGNS = {
    "ignition": {
        "shell": [(-2.19, .78, .58, .66), (-1.87, .89, .67, .74), (-1.36, .96, .75, .79),
                  (-.82, .91, .72, .83), (.25, .91, .75, .84), (1.21, .96, .76, .82),
                  (1.87, .91, .71, .78), (2.16, .83, .66, .72)],
        "glass": [(-.89, .69, .78, .85, .88), (-.37, .63, .82, 1.15, 1.26),
                  (.38, .60, .82, 1.14, 1.23), (1.35, .68, .78, .83, .88)],
        "roof": [(-.43, .57, 1.21, 1.25, 1.29), (-.18, .61, 1.23, 1.28, 1.32),
                 (.31, .59, 1.21, 1.26, 1.32), (.61, .51, 1.15, 1.19, 1.24)],
        "paint": (.46, .027, .020), "wing": (0, 1.85, .79), "seams": (-.46, .64),
    },
    "finch": {
        "shell": [(-1.91, .75, .63, .75), (-1.68, .86, .72, .82), (-1.23, .94, .77, .86),
                  (-.74, .91, .75, .89), (.33, .91, .77, .91), (1.23, .93, .79, .91),
                  (1.70, .87, .81, .91), (1.90, .81, .77, .87)],
        "glass": [(-.88, .68, .82, .91, .94), (-.29, .63, .86, 1.30, 1.44),
                  (.88, .62, .88, 1.38, 1.48), (1.61, .61, .87, 1.31, 1.40),
                  (1.80, .67, .86, .93, .98)],
        "roof": [(-.35, .55, 1.39, 1.42, 1.46), (.12, .63, 1.43, 1.49, 1.52),
                 (1.30, .62, 1.40, 1.46, 1.51), (1.63, .58, 1.31, 1.38, 1.44)],
        "paint": (.76, .43, .045), "wing": (0, 1.62, 1.40), "seams": (-.44, .67),
    },
    "rook": {
        "shell": [(-2.27, .83, .60, .73), (-2.01, .94, .73, .85), (-1.33, .98, .80, .89),
                  (-.74, .97, .78, .92), (.26, .96, .80, .93), (1.25, .98, .82, .96),
                  (1.95, .93, .78, .94), (2.25, .89, .76, .88)],
        "glass": [(-.87, .72, .86, .91, .96), (-.33, .66, .87, 1.28, 1.39),
                  (.76, .66, .89, 1.31, 1.41), (1.43, .70, .91, .99, 1.05)],
        "roof": [(-.39, .59, 1.34, 1.38, 1.41), (-.02, .66, 1.39, 1.45, 1.48),
                 (.64, .65, 1.38, 1.43, 1.46), (.98, .59, 1.29, 1.35, 1.40)],
        "paint": (.052, .22, .58), "wing": (0, 1.90, .94), "seams": (-.46, .36, .99),
    },
    "vesper": {
        "shell": [(-1.99, .75, .48, .57), (-1.72, .88, .56, .64), (-1.25, .97, .65, .73),
                  (-.68, .89, .63, .72), (.20, .85, .65, .73), (1.20, .97, .73, .82),
                  (1.70, .96, .69, .75), (1.99, .85, .61, .66)],
        "glass": [(-.65, .66, .69, .75, .80), (-.26, .59, .70, 1.02, 1.10),
                  (.32, .58, .72, 1.04, 1.12), (.83, .64, .76, .81, .91)],
        "roof": [(-.30, .51, 1.05, 1.11, 1.15), (.02, .57, 1.10, 1.16, 1.20),
                 (.43, .55, 1.08, 1.13, 1.18), (.67, .49, .98, 1.04, 1.11)],
        "paint": (.12, .56, .42), "wing": (0, 1.73, .72), "seams": (-.48, .59),
    },
    "lark": {
        "shell": [(-2.24, .82, .69, .84), (-1.92, .91, .77, .91), (-1.22, .98, .83, .95),
                  (-.70, .94, .84, .98), (.35, .94, .86, 1.0), (1.23, .98, .88, 1.02),
                  (1.91, .94, .88, 1.01), (2.23, .88, .81, .96)],
        "glass": [(-.91, .73, .90, .96, 1.02), (-.34, .67, .91, 1.40, 1.49),
                  (1.57, .65, .91, 1.43, 1.52), (2.02, .70, .93, 1.25, 1.34),
                  (2.20, .72, .92, .98, 1.02)],
        "roof": [(-.39, .55, 1.43, 1.47, 1.51), (.06, .65, 1.47, 1.52, 1.55),
                 (1.60, .64, 1.46, 1.52, 1.55), (1.98, .57, 1.32, 1.37, 1.42)],
        "paint": (.68, .35, .06), "wing": (0, 1.83, 1.43), "seams": (-.46, .36, 1.16),
    },
    "strata": {
        "shell": [(-2.26, .85, .53, .67), (-1.97, .95, .65, .79), (-1.25, 1.01, .73, .83),
                  (-.62, .95, .71, .84), (.41, .94, .74, .86), (1.22, 1.01, .77, .89),
                  (1.91, .99, .77, .87), (2.28, .91, .69, .79)],
        "glass": [(-.66, .74, .76, .81, .86), (-.14, .64, .79, 1.14, 1.22),
                  (.57, .64, .79, 1.17, 1.24), (1.49, .73, .82, .91, .95),
                  (1.88, .75, .82, .85, .89)],
        "roof": [(-.19, .55, 1.18, 1.21, 1.25), (.13, .65, 1.21, 1.25, 1.28),
                 (.65, .61, 1.20, 1.23, 1.27), (1.14, .57, 1.04, 1.08, 1.15)],
        "paint": (.27, .10, .51), "wing": (0, 1.98, .86), "seams": (-.22, .98),
    },
    "kite": {
        "shell": [(-1.99, .77, .53, .69), (-1.72, .86, .64, .77), (-1.23, .92, .69, .81),
                  (-.66, .89, .70, .82), (.41, .89, .73, .85), (1.21, .93, .76, .89),
                  (1.71, .86, .76, .89), (1.96, .80, .71, .83)],
        "glass": [(-.78, .67, .74, .82, .90), (-.23, .62, .79, 1.22, 1.34),
                  (.74, .63, .80, 1.23, 1.34), (1.60, .66, .83, .95, 1.04)],
        "roof": [(-.26, .51, 1.28, 1.32, 1.37), (.11, .61, 1.32, 1.37, 1.40),
                 (.77, .59, 1.31, 1.36, 1.39), (1.03, .55, 1.24, 1.28, 1.33)],
        "paint": (.08, .37, .54), "wing": (0, 1.58, .90), "seams": (-.34, .81),
    },
}

AXLES = {"FL": (.82, -1.25), "FR": (-.82, -1.25), "RL": (.82, 1.23), "RR": (-.82, 1.23)}
SOCKETS = {"socket_front_splitter", "socket_rear_wing"}
EXPORTS = ROOT / "game/assets"
SOURCES = ROOT / "art/blender"


def blank():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for collection in tuple(bpy.data.collections):
        bpy.data.collections.remove(collection)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    bpy.context.preferences.filepaths.save_version = 0


def finishes(color):
    paint = material("Factory clearcoat", color, .43, .27)
    paint.node_tree.nodes.get("Principled BSDF").inputs["Coat Weight"].default_value = .61
    return {
        "paint": paint,
        "glass": material("Smoke glass", (.025, .054, .079), .58, .20),
        "rubber": material("Tire rubber", (.019, .021, .022), .0, .81),
        "trim": material("Carbon composite", (.023, .029, .038), .27, .42),
        "silver": material("Machined alloy", (.47, .52, .61), .74, .29),
        "sidewall": material("Sidewall stripe", (.044, .05, .064), .0, .72),
        "disc": material("Brake steel", (.11, .13, .17), .73, .36),
        "red": material("Ruby rear lamps", (.47, .009, .014), emission=1.4),
        "white": material("White DRL", (.74, .88, 1.), emission=1.4),
        "amber": material("Fog lamp amber", (.88, .59, .042), emission=1.3),
    }


def create_mesh(name, vertices, faces, finish):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(finish)
    return obj


def dimensions_at(profile, y):
    for low, high in zip(profile, profile[1:]):
        if y <= high[0]:
            factor = (y - low[0]) / (high[0] - low[0])
            return [a + (b - a) * factor for a, b in zip(low[1:], high[1:])]
    return profile[-1][1:]


def shell(name, profile, steps, paint):
    """Shape clearance into both sidewalls while keeping the belly closed."""
    start, end = profile[0][0], profile[-1][0]
    sections = {row[0] for row in profile}
    sections.update(start + (end - start) * i / steps for i in range(steps + 1))
    for _, y in AXLES.values():
        sections.update(y + .39 * math.cos(math.pi * n / 10) for n in range(11))
    vertices = []
    for y in sorted(value for value in sections if start <= value <= end):
        width, belt, deck = dimensions_at(profile, y)
        distance = min(abs(y + 1.25), abs(y - 1.23))
        cut = .34 + math.sqrt(.395 ** 2 - distance ** 2) if distance < .395 else .34
        bottom = max(.29, cut - .05)
        rocker = min(bottom, belt - .018)
        shoulder = min(belt - .012, max(.50, rocker + .065))
        vertices.extend([
            (-width * .63, y, .29), (-width * .95, y, rocker),
            (-width, y, shoulder), (-width * .966, y, belt), (-width * .82, y, deck),
            (width * .82, y, deck), (width * .966, y, belt), (width, y, shoulder),
            (width * .95, y, rocker), (width * .63, y, .29),
        ])
    ring = 10
    faces = [tuple(reversed(range(ring)))]
    for offset in range(0, len(vertices) - ring, ring):
        for corner in range(ring):
            a = offset + corner
            b = offset + (corner + 1) % ring
            faces.append((a, b, b + ring, a + ring))
    faces.append(tuple(range(len(vertices) - ring, len(vertices))))
    return create_mesh(name, vertices, faces, paint)


def spacer(name, pos):
    obj = bpy.data.objects.new(name, None)
    obj.location = pos
    obj.empty_display_type = "ARROWS"
    obj.empty_display_size = .20
    bpy.context.collection.objects.link(obj)
    return obj


def cylinder(name, pos, radius, depth, sides, finish):
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=sides, radius=radius, depth=depth, location=pos, rotation=(0, math.pi / 2, 0),
    )
    obj = bpy.context.object
    obj.name = name
    obj.data.materials.append(finish)
    return obj


def hood_and_hatch(prefix, design, paint, detail):
    profile = design["shell"]
    front, rear = profile[0][0], profile[-1][0]
    hood = [front + .13, front + .43, -.89]
    deck = [1.45 if prefix != "car_finch" else 1.68, rear - .07]
    for name, lines in (("hood", hood), ("rear_panel", deck)):
        points = []
        for y in lines:
            width, _, top = dimensions_at(profile, y)
            points.extend([(-width * .72, y, top + .009), (width * .72, y, top + .009)])
        faces = [(i, i + 1, i + 3, i + 2) for i in range(0, len(points) - 2, 2)]
        create_mesh(prefix + "_panel_" + name, points, faces, paint)
    if detail == 0:
        for side in (-1, 1):
            for index, y in enumerate(design["seams"][:-1]):
                end = design["seams"][index + 1]
                points = []
                for value in (y + .021, end - .021):
                    width, belt, _ = dimensions_at(profile, value)
                    x = side * width * 1.001
                    points.extend([(x * .965, value, belt - .006), (x, value, .46)])
                name = f"{prefix}_panel_door_{side}_{index}"
                face = (0, 1, 3, 2) if side > 0 else (2, 3, 1, 0)
                create_mesh(name, points, [face], paint)


def details(prefix, design, m, lod):
    front, rear = design["shell"][0][0], design["shell"][-1][0]
    level = {"car_ignition": .64, "car_finch": .73, "car_rook": .70, "car_vesper": .56,
             "car_lark": .78, "car_strata": .68, "car_kite": .65}[prefix]
    bevel = .025 if lod == 0 else .0
    face_bevel = .017 if lod == 1 else bevel
    box(prefix + "_grille", (0, front - .011, level - .095), (1.04, .065, .136), m["trim"], face_bevel)
    box(prefix + "_bumper", (0, rear - .022, .44), (1.58, .15, .105), m["trim"], bevel)
    for side in (-1, 1):
        light = .16 if prefix == "car_finch" else .33
        height = .12 if prefix == "car_finch" else .061
        box(prefix + f"_headlight_{side}", (side * .57, front - .025, level),
            (light, .048, height), m["white"], face_bevel)
        rear_size = (.12, .055, .22) if prefix in ("car_finch", "car_lark") else (.38, .055, .077)
        tail_height = {"car_ignition": .615, "car_finch": .77, "car_rook": .74, "car_vesper": .60,
                       "car_lark": .87, "car_strata": .72, "car_kite": .76}[prefix]
        box(prefix + f"_taillight_{side}", (side * .585, rear + .012, tail_height),
            rear_size, m["red"], bevel)
        if lod == 2:
            continue
        width = .77 if prefix == "car_finch" else .85
        box(prefix + f"_mirror_{side}", (side * width, -.44, 1.06), (.158, .156, .080),
            m["trim"], bevel)
        if lod == 0:
            box(prefix + f"_mirror_stem_{side}", (side * (width - .145), -.44, 1.055),
                (.20, .054, .035), m["trim"], .008)
        box(prefix + f"_sill_{side}", (side * .83, .0, .369), (.145, 1.48, .087),
            m["trim"], bevel)
        if lod == 0:
            box(prefix + f"_handle_{side}", (side * .922, .40, .687), (.035, .107, .021),
                m["silver"], .006)
            box(prefix + f"_exhaust_{side}", (side * .54, rear + .052, .43), (.138, .14, .064),
                m["silver"], .01)
    if prefix == "car_rook" and lod < 2:
        box(prefix + "_scoop", (0, -1.32, .91), (.57, .36, .095), m["trim"], bevel)
        for side in (-1, 1):
            box(prefix + f"_fog_{side}", (side * .66, front - .035, .48), (.14, .08, .084),
                m["amber"], bevel)
            box(prefix + f"_mudflap_{side}", (side * .85, 1.60, .36), (.235, .045, .32),
                m["trim"], .0)
    if prefix == "car_ignition" and lod < 2:
        box(prefix + "_tail_trim", (0, rear + .019, .675), (1.27, .035, .097), m["trim"], bevel)
    if prefix == "car_lark":
        for side in (-1, 1):
            box(prefix + f"_roof_rail_{side}", (side * .48, .76, 1.55), (.058, 1.5, .11),
                m["trim"], bevel)
            box(prefix + f"_fog_{side}", (side * .28, front - .045, .65), (.19, .09, .12),
                m["amber"], bevel)
        box(prefix + "_front_plate", (0, front + .01, .48), (.95, .15, .10), m["silver"], bevel)
    if prefix == "car_strata":
        box(prefix + "_tail_trim", (0, rear + .007, .72), (1.49, .05, .14), m["trim"], bevel)
        box(prefix + "_tail_accent", (0, rear + .037, .72), (.57, .018, .036), m["red"], bevel)
        if lod < 2:
            for side in (-1, 1):
                box(prefix + f"_hood_vent_{side}", (side * .43, -1.47, .82), (.13, .41, .055),
                    m["trim"], bevel)


def build_shell(car_id, design, level, m):
    previous = set(bpy.context.scene.objects)
    prefix = f"car_{car_id}"
    shell(prefix + "_body", design["shell"], [44, 32, 14][level], m["paint"])
    loft(prefix + "_cabin", design["glass"], m["glass"])
    loft(prefix + "_panel_roof", design["roof"], m["paint"])
    if level < 2:
        hood_and_hatch(prefix, design, m["paint"], level)
    details(prefix, design, m, level)
    if level == 0:
        front = design["shell"][0][0]
        spacer("socket_front_splitter", (0, front + .045, .415))
        spacer("socket_rear_wing", design["wing"])
        spacer("socket_exhaust", (.54, design["shell"][-1][0], .43))
    objects = [obj for obj in bpy.context.scene.objects if obj not in previous]
    if level > 0:
        body = next(obj for obj in objects if obj.name.startswith(prefix + "_body"))
        decimate = body.modifiers.new("Simplify sidewall", "DECIMATE")
        decimate.ratio = .85 if level == 1 else .58
        # Bake after decimation so every surviving corner receives its own value.
        bpy.context.view_layer.objects.active = body
        bpy.ops.object.modifier_apply(modifier=decimate.name)
    return objects


def parent_at_world(component, pivot):
    bpy.context.view_layer.update()
    transform = component.matrix_world.copy()
    component.parent = pivot
    component.matrix_world = transform


def wheels(car_id, m):
    prefix = f"car_{car_id}"
    spokes, width = {"ignition": (5, .266), "finch": (4, .225), "rook": (7, .252),
                     "vesper": (6, .235), "lark": (8, .248), "strata": (5, .276), "kite": (4, .236)}[car_id]
    for name, (x, y) in AXLES.items():
        outward = math.copysign(1, x)
        pivot = spacer(f"{prefix}_wheel_{name}", (x, y, .33))
        tire = cylinder(f"{prefix}_tire_{name}", pivot.location, .33, width, 36, m["rubber"])
        bevel = tire.modifiers.new("Rounded shoulder", "BEVEL")
        bevel.width = .018
        bevel.segments = 2
        tire.modifiers.new("Face normals", "WEIGHTED_NORMAL")
        exterior = x + outward * width * .5
        stripe = cylinder(f"{prefix}_stripe_{name}", (exterior, y, .33), .259, .005, 36, m["sidewall"])
        rim = cylinder(f"{prefix}_rim_{name}", (exterior + outward * .004, y, .33),
                       .231, .008, 36, m["silver"])
        inset = cylinder(f"{prefix}_inset_{name}", (exterior + outward * .009, y, .33),
                         .205, .009, 36, m["trim"])
        disc = cylinder(f"{prefix}_disc_{name}", (exterior + outward * .016, y, .33),
                        .147, .008, 28, m["disc"])
        cap = cylinder(f"{prefix}_hub_cap_{name}", (exterior + outward * .025, y, .33),
                       .055, .024, 16, m["silver"])
        for component in (tire, stripe, rim, inset, disc, cap):
            parent_at_world(component, pivot)
        for index in range(spokes):
            theta = math.tau * index / spokes
            at = (exterior + outward * .024, y - .122 * math.sin(theta), .33 + .122 * math.cos(theta))
            spoke = box(f"{prefix}_spoke_{name}_{index}", at, (.025, .044, .177), m["silver"], .006)
            spoke.rotation_euler.x = theta
            parent_at_world(spoke, pivot)

        brake = spacer(f"{prefix}_brake_{name}", pivot.location)
        caliper = box(f"{prefix}_caliper_{name}", (exterior + outward * .022, y + .129, .387),
                      (.029, .063, .089), m["red"], .008)
        parent_at_world(caliper, brake)


def triangles(objects):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    count = 0
    for obj in objects:
        if obj.type != "MESH":
            continue
        evaluated = obj.evaluated_get(depsgraph)
        mesh = evaluated.to_mesh()
        mesh.calc_loop_triangles()
        count += len(mesh.loop_triangles)
        evaluated.to_mesh_clear()
    return count


def export(objects, output):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=str(output), export_format="GLB", use_selection=True, export_apply=True,
        export_vertex_color="ACTIVE",
    )


def store_collection(name, objects):
    collection = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(collection)
    for obj in objects:
        for current in tuple(obj.users_collection):
            current.objects.unlink(obj)
        collection.objects.link(obj)
    return collection


def studio(output, scale, subject=(0, 0, .60)):
    floor = material("Studio floor", (.09, .12, .16), .18, .50)
    box("Studio floor", (0, 0, -.11), (200, 200, .2), floor, 0)
    focus = Vector(subject)
    bpy.ops.object.camera_add(location=focus + Vector((5.7, -7.8, 3.1)))
    camera = bpy.context.object
    camera.rotation_euler = (focus - camera.location).to_track_quat("-Z", "Y").to_euler()
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = scale
    scene = bpy.context.scene
    scene.camera = camera
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 22
    scene.cycles.use_denoising = False
    scene.render.resolution_x = 960
    scene.render.resolution_y = 640
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs[0].default_value = (.28, .37, .54, 1)
    for pos, energy, color, size in [
        ((1, -4, 5), 1200, (1.0, .83, .72), 5.5),
        ((-4, 4, 5), 1400, (.57, .76, 1.0), 5.2),
        ((5, 2, 3), 520, (1.0, .44, .27), 3.0),
    ]:
        bpy.ops.object.light_add(type="AREA", location=pos)
        light = bpy.context.object
        light.rotation_euler = (focus - light.location).to_track_quat("-Z", "Y").to_euler()
        light.data.energy = energy
        light.data.color = color
        light.data.size = size
    scene.render.filepath = str(output)
    bpy.ops.render.render(write_still=True)


def build_car(car_id, preview_dir):
    blank()
    design = DESIGNS[car_id]
    m = finishes(design["paint"])
    budgets = []
    for level in range(3):
        objects = build_shell(car_id, design, level, m)
        names = {obj.name for obj in objects}
        if level == 0 and not SOCKETS <= names:
            raise RuntimeError(f"{car_id} is missing an attachment socket")
        bake(objects)
        budget = triangles(objects)
        budgets.append(budget)
        export(objects, EXPORTS / f"vehicles/{car_id}_lod{level}.glb")
        collection = store_collection(f"LOD{level}", objects)
        if level > 0:
            collection.hide_render = True
            collection.hide_viewport = True
    if not 0 < budgets[2] < budgets[1] < budgets[0] < 120000:
        raise RuntimeError(f"Unexpected LOD triangle counts for {car_id}: {budgets}")
    before_wheels = set(bpy.context.scene.objects)
    wheels(car_id, m)
    wheel_objects = [obj for obj in bpy.context.scene.objects if obj not in before_wheels]
    bpy.context.view_layer.update()
    for suffix, (x, y) in AXLES.items():
        pivot = bpy.data.objects[f"car_{car_id}_wheel_{suffix}"].matrix_world.translation
        if (pivot - Vector((x, y, .33))).length > .001:
            raise RuntimeError(f"Incorrect {suffix} wheel pivot on {car_id}")
    hull_size = {"ignition": (1.83, 4.18), "finch": (1.76, 3.69), "rook": (1.87, 4.36),
                 "vesper": (1.79, 3.87), "lark": (1.85, 4.31), "strata": (1.90, 4.40), "kite": (1.77, 3.81)}[car_id]
    collision = box(f"car_{car_id}_collision", (0, 0, .78),
                    (hull_size[0], hull_size[1], .62), m["trim"], .0)
    export([*wheel_objects, collision], EXPORTS / f"vehicles/{car_id}_hardware.glb")
    store_collection("Wheels and Brakes", wheel_objects)
    hull = store_collection("Collision Hull", [collision])
    hull.hide_render = True
    hull.hide_viewport = True
    bpy.ops.wm.save_as_mainfile(filepath=str(SOURCES / f"{car_id}.blend"))
    print(f"REDLINE {car_id} shell LOD triangles: {budgets}", flush=True)
    if preview_dir:
        studio(preview_dir / f"{car_id}.png", 5.8)


def make_part(part_id, m):
    if part_id.startswith("wing"):
        height = .23 if part_id == "wing_club" else .465
        width = 1.43 if part_id == "wing_club" else 1.72
        box("part_aero_" + part_id, (0, .02, height), (width, .275, .042), m["trim"], .016)
        for side in (-1, 1):
            support = box("wing_support", (side * width * .30, 0, height * .49),
                          (.062, .107, height), m["silver"], .012)
            support.rotation_euler.x = .13
            box("wing_endplate", (side * width * .49, .02, height + .02),
                (.039, .331, .112), m["trim"], .012)
        return
    depth = .18 if part_id == "splitter_road" else .39
    box("part_aero_" + part_id, (0, -depth * .29, 0), (1.61, depth, .057), m["trim"], .020)
    if part_id == "splitter_race":
        for side in (-1, 1):
            box("splitter_endplate", (side * .764, -.10, .05), (.061, .29, .107), m["trim"], .012)


def build_kit(preview_dir):
    blank()
    m = finishes((.15, .18, .23))
    parts = ["wing_club", "wing_race", "splitter_road", "splitter_race"]
    for index, part_id in enumerate(parts):
        previous = set(bpy.context.scene.objects)
        make_part(part_id, m)
        objects = [obj for obj in bpy.context.scene.objects if obj not in previous]
        if triangles(objects) > 3000:
            raise RuntimeError(f"{part_id} exceeds the standalone part budget")
        export(objects, EXPORTS / f"parts/{part_id}.glb")
        for obj in objects:
            obj.location += Vector((2.1 * (index % 2) - 1.05, 1.45 * (index // 2) - .725, .14))
        store_collection(part_id, objects)
    bpy.ops.wm.save_as_mainfile(filepath=str(SOURCES / "aero_kit.blend"))
    if preview_dir:
        studio(preview_dir / "aero-kit.png", 5.2, (0, 0, .15))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--preview-dir", type=Path)
    parser.add_argument("--car", action="append", choices=DESIGNS)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    if args.preview_dir:
        args.preview_dir = args.preview_dir.resolve()
        args.preview_dir.mkdir(parents=True, exist_ok=True)
    for folder in (EXPORTS / "vehicles", EXPORTS / "parts", SOURCES):
        folder.mkdir(parents=True, exist_ok=True)
    for car_id in args.car or DESIGNS:
        build_car(car_id, args.preview_dir)
    if not args.car:
        build_kit(args.preview_dir)


if __name__ == "__main__":
    main()
