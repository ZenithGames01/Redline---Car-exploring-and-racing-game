"""Build high-detail render meshes for REDLINE's shared chassis and suspension."""
import argparse
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_roster import AXLES, DESIGNS, EXPORTS, SOURCES, blank, box, create_mesh, export
from build_roster import cylinder, dimensions_at, finishes, loft, shell, studio, triangles
from build_prototype import material

# Fascia proportions, rim design and the width of each car's tire.
TRIM = {
    "ignition": (.64, .32, .64, .26, 5),
    "finch": (.74, .19, .75, .22, 4),
    "rook": (.73, .32, .76, .25, 7),
    "vesper": (.56, .37, .61, .23, 6),
    "lark": (.79, .31, .87, .25, 8),
    "strata": (.67, .43, .72, .27, 5),
    "kite": (.65, .34, .76, .23, 6),
}


def joined(name, objects):
    bpy.ops.object.select_all(action="DESELECT")
    for item in objects:
        bpy.context.view_layer.objects.active = item
        # Evaluate rounded panel edges before joining, which drops inactive modifiers.
        for modifier in list(item.modifiers):
            bpy.ops.object.modifier_apply(modifier=modifier.name)
        item.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    result = bpy.context.object
    result.name = name
    result.data.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return result


def bevel_shape(obj, radius):
    edge = obj.modifiers.new("Panel form radius", "BEVEL")
    edge.width = radius
    edge.segments = 4
    edge.limit_method = "ANGLE"
    edge.angle_limit = .17
    edge.harden_normals = True
    obj.modifiers.new("Weighted panel normals", "WEIGHTED_NORMAL")
    return obj


def fascia(design, config, m):
    front, rear = design["shell"][0][0], design["shell"][-1][0]
    head, width, tail, _, _ = config
    pieces = []
    back = []
    front_width, _, front_top = design["shell"][0][1:]
    rear_width, _, rear_top = design["shell"][-1][1:]
    pieces.append(box("Painted front fascia", (0, front + .038, (front_top + .36) / 2),
                      (front_width * 1.92, .176, front_top - .36), m["paint"], .074))
    pieces.append(box("Painted rear fascia", (0, rear - .033, (rear_top + .38) / 2),
                      (rear_width * 1.93, .143, rear_top - .38), m["paint"], .058))
    grille_y = front - .063
    pieces.append(box("Intake recessed surround", (0, grille_y, head - .146),
                      (1.04 if width < .30 else 1.16, .064, .185), m["black"], .028))
    for row in range(3):
        for column in range(13):
            pieces.append(box("Intake grille louver", ((column - 6) * (.072 if width < .30 else .084), grille_y - .037,
                              head - .207 + row * .048), (.062, .015, .013), m["trim"], .003))
    pieces.append(box("Front lip", (0, front + .035, .355), (1.53, .285, .060), m["trim"], .017))
    pieces.append(box("Rear diffuser", (0, rear - .025, .374), (1.48, .23, .073), m["trim"], .016))
    for side in (-1, 1):
        x = side * .566
        pieces.append(box("Headlamp dark housing", (x, front - .053, head),
                          (width + .045, .105, .125), m["black"], .024))
        for lens in (-1, 1):
            pieces.append(box("Projector lens", (x + lens * width * .22, front - .108, head + .014),
                              (width * .37, .021, .058), m["silver"], .016))
        pieces.append(box("Daytime running strip", (x, front - .122, head - .030),
                          (width, .014, .015), m["white"], .006))
        pieces.append(box("Tail lamp housing", (x, rear + .026, tail),
                          (width + .06, .09, .103), m["black"], .02))
        for height in (-.019, .019):
            back.append(box("Tail lamp optical bar", (x, rear + .077, tail + height),
                            (width, .02, .024), m["red"], .008))
        pieces.append(box("Corner reflector", (side * .793, rear + .037, .49),
                          (.104, .023, .035), m["red"], .006))
        pieces.append(box("Exhaust heat shield", (side * .58, rear + .048, .398),
                          (.172, .20, .088), m["silver"], .022))
        pieces.append(box("Dark exhaust outlet", (side * .58, rear + .154, .398),
                          (.124, .016, .046), m["black"], .012))
        for blade in range(3):
            pieces.append(box("Underbody diffuser blade", (side * (.34 + blade * .13), rear - .045,
                              .34), (.026, .265, .11), m["black"], .006))
    return pieces, back


def rounded_strip(name, points, radius, m):
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = radius
    curve.bevel_resolution = 2
    spline = curve.splines.new("BEZIER")
    spline.bezier_points.add(len(points) - 1)
    for point, position in zip(spline.bezier_points, points):
        point.co = position
        point.handle_left_type = "AUTO"
        point.handle_right_type = "AUTO"
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.convert(target="MESH")
    bpy.context.object.data.materials.append(m)
    return bpy.context.object


def panel_details(design, m):
    profile = design["shell"]
    front = profile[0][0]
    pieces = []
    for side in (-1, 1):
        points = []
        for y in [front + .27, front + .58, -.89]:
            width, _, top = dimensions_at(profile, y)
            points.append((side * width * .67, y, top + .004))
        pieces.append(rounded_strip("Hood shut line", points, .0034, m["black"]))
        for y in design["seams"][:-1]:
            width, belt, _ = dimensions_at(profile, y + .53)
            pieces.append(box("Inset door handle", (side * width * .982, y + .53, belt - .04),
                              (.024, .132, .027), m["trim"], .009))
        if len(design["glass"]) >= 4:
            a, b = design["glass"][1:3]
            y = (a[0] + b[0]) * .5
            width = (a[1] + b[1]) * .5
            belt = (a[2] + b[2]) * .5
            top = (a[3] + b[3]) * .5
            points = [(side * width * .89, y, belt + .015),
                      (side * width * 1.01, y, top - .019),
                      (side * width * .86, y, top + .053)]
            pieces.append(rounded_strip("Window pillar seal", points, .023, m["trim"]))
    return pieces


def cabin(design, m):
    profile = design["glass"]
    glass = bevel_shape(loft("Glass", profile, m["glass"]), .025)
    roof = bevel_shape(loft("Painted roof", design["roof"], m["paint"]), .018)
    parts = [glass, roof]
    for side in (-1, 1):
        a, b = profile[0], profile[1]
        at = Vector((side * a[1] * .844, a[0] - .007, a[4] - .013))
        end = Vector((side * b[1] * .844, b[0] - .007, b[4] - .013))
        rail = box("Windshield perimeter", (at + end) / 2,
                   (.053, .044, (end - at).length), m["trim"], .014)
        rail.rotation_euler = (end - at).to_track_quat("Z", "Y").to_euler()
        parts.append(rail)
        parts.append(box("Mirror housing", (side * .838, a[0] + .36, b[2] + .132),
                         (.218, .212, .124), m["paint"], .036))
        parts.append(box("Mirror glass", (side * .838, a[0] + .478, b[2] + .133),
                         (.171, .026, .082), m["silver"], .013))
    return parts


def revolved(name, sections, finish, segments=72):
    points = [(x, radius * math.sin(i * math.tau / segments),
               radius * math.cos(i * math.tau / segments))
              for x, radius in sections for i in range(segments)]
    faces = []
    for ring in range(len(sections)):
        a, b = ring * segments, ((ring + 1) % len(sections)) * segments
        for index in range(segments):
            following = (index + 1) % segments
            faces.append((a + index, b + index, b + following, a + following))
    mesh = create_mesh(name, points, faces, finish)
    for face in mesh.data.polygons:
        face.use_smooth = True
    return mesh


def running_gear(corner, config, m):
    x, _ = AXLES[corner]
    # The runtime car faces the opposite way from the authoring rig.
    side = math.copysign(1.0, x)
    width, spokes = config[3:]
    edge = width * .5
    tire = revolved("Radial tire", [(-edge, .218), (-edge, .288), (-edge * .83, .313),
                     (-edge * .60, .324), (edge * .60, .324), (edge * .83, .313),
                     (edge, .288), (edge, .218)], m["rubber"])
    parts = [tire]
    for index in range(38):
        theta = index * math.tau / 38
        for shoulder in (-1, 1):
            angle = theta + shoulder * .035
            block = box("Angled tread block", (shoulder * edge * .45,
                        math.sin(angle) * .323, math.cos(angle) * .323),
                        (edge * .78, .024, .011), m["rubber"], .0)
            block.rotation_euler.x = -angle
            block.rotation_euler.z = shoulder * .29
            parts.append(block)
    rim_x = side * (edge + .002)
    rim = [(rim_x - side * .038, .231), (rim_x, .231), (rim_x + side * .006, .224),
           (rim_x + side * .006, .205), (rim_x - side * .024, .205)]
    parts.append(revolved("Machined rim lip", rim if side > 0 else rim[::-1], m["silver"]))
    parts.append(cylinder("Brake rotor", (rim_x - side * .055, 0, 0), .17, .014, 54, m["disc"]))
    parts.append(cylinder("Center cap", (rim_x + side * .001, 0, 0), .068, .04, 36, m["silver"]))
    for index in range(spokes):
        theta = index * math.tau / spokes
        arm = box("Forged directional spoke", (rim_x - side * .014,
                  -.131 * math.sin(theta), .131 * math.cos(theta)),
                  (.035, .031, .169), m["silver"], .010)
        arm.rotation_euler.x = theta
        parts.append(arm)
    for index in range(5):
        theta = index * math.tau / 5
        at = (rim_x + side * .026, .039 * math.sin(theta), .039 * math.cos(theta))
        parts.append(cylinder("Recessed wheel bolt", at, .008, .012, 8, m["black"]))
    wheel = joined("wheel_" + corner, parts)
    caliper = box("brake_" + corner, (rim_x - side * .038, .139, .051),
                  (.043, .085, .102), m["caliper"], .016)
    bpy.context.view_layer.objects.active = caliper
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return wheel, caliper


def build_detail(car_id, preview_path):
    blank()
    design = DESIGNS[car_id]
    palette = finishes(design["paint"])
    palette["paint"].name = "Exterior clearcoat"
    palette["paint"].node_tree.nodes.get("Principled BSDF").inputs["Coat Roughness"].default_value = .13
    palette["glass"] = material("Laminated smoke glass", (.033, .053, .079), .42, .15)
    palette["black"] = material("Recessed intake", (.012, .015, .017), .1, .77)
    palette["caliper"] = material("Powder coated caliper", (.45, .087, .026), .22, .34)
    config = TRIM[car_id]
    pieces, tail = fascia(design, config, palette)
    shape = shell("Painted skin", design["shell"], 78, palette["paint"])
    bpy.context.view_layer.objects.active = shape
    shape.select_set(True)
    edit = shape.modifiers.new("Curved panel definition", "SUBSURF")
    edit.levels = edit.render_levels = 2
    for polygon in shape.data.polygons:
        polygon.use_smooth = True
    pieces.extend(panel_details(design, palette))
    pieces.insert(0, shape)
    chassis = joined("body", pieces)
    greenhouse = joined("cabin", cabin(design, palette))
    lights = joined("tail_lenses", tail)
    hardware = [piece for corner in AXLES for piece in running_gear(corner, config, palette)]
    model = [chassis, greenhouse, lights, *hardware]
    bpy.context.view_layer.update()
    print(f"REDLINE {car_id}: {triangles(model)} high-detail triangles", flush=True)
    export(model, EXPORTS / f"vehicles/detail/{car_id}.glb")
    for corner, (x, y) in AXLES.items():
        bpy.data.objects["wheel_" + corner].location = Vector((x, y, .33))
        bpy.data.objects["brake_" + corner].location = Vector((x, y, .33))
    if car_id == "strata":
        bpy.ops.wm.save_as_mainfile(filepath=str(SOURCES / "strata_detail.blend"))
    if preview_path:
        studio(preview_path / f"{car_id}-detail.png", 5.7)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--car", action="append", choices=DESIGNS)
    parser.add_argument("--preview-dir", type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    (EXPORTS / "vehicles/detail").mkdir(parents=True, exist_ok=True)
    if args.preview_dir:
        args.preview_dir = args.preview_dir.resolve()
        args.preview_dir.mkdir(parents=True, exist_ok=True)
    for car_id in args.car or DESIGNS:
        build_detail(car_id, args.preview_dir)


if __name__ == "__main__":
    main()
