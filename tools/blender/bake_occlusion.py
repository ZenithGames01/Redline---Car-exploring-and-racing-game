"""Bake local ambient accessibility to a glTF-compatible vertex color layer."""
import math

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree


def bake(objects, distance=.65, samples=24):
    meshes = [obj for obj in objects if obj.type == "MESH"]
    bpy.context.view_layer.update()
    geometry = _build_tree(meshes)
    directions = []
    golden_angle = math.pi * (3.0 - math.sqrt(5.0))
    for sample in range(samples):
        z = math.sqrt((sample + .5) / samples)
        radial = math.sqrt(1.0 - z ** 2)
        phi = sample * golden_angle
        directions.append(Vector((math.cos(phi) * radial, math.sin(phi) * radial, z)))

    for obj in meshes:
        mesh = obj.data
        colors = mesh.color_attributes.new(name="Baked Occlusion", type="FLOAT_COLOR", domain="CORNER")
        mesh.color_attributes.active_color = colors
        matrix = obj.matrix_world
        normal_matrix = matrix.to_3x3().inverted().transposed()
        for face in mesh.polygons:
            normal = (normal_matrix @ face.normal).normalized()
            tangent = normal.cross(Vector((0, 0, 1)))
            if tangent.length_squared < .05:
                tangent = normal.cross(Vector((0, 1, 0)))
            tangent.normalize()
            bitangent = normal.cross(tangent)
            for index in face.loop_indices:
                vertex = mesh.vertices[mesh.loops[index].vertex_index].co
                origin = (matrix @ vertex.lerp(face.center, .025)) + normal * .002
                shadow = 0.0
                for sample in directions:
                    ray = tangent * sample.x + bitangent * sample.y + normal * sample.z
                    *_, hit = geometry.ray_cast(origin, ray, distance)
                    if hit is not None:
                        shadow += 1.0 - hit / distance
                light = 1.0 - shadow / samples * .53
                colors.data[index].color = (light, light, light, 1.0)


def _build_tree(objects):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    vertices, triangles = [], []
    for obj in objects:
        evaluated = obj.evaluated_get(depsgraph)
        mesh = evaluated.to_mesh()
        mesh.calc_loop_triangles()
        offset = len(vertices)
        vertices.extend(evaluated.matrix_world @ vert.co for vert in mesh.vertices)
        triangles.extend(tuple(offset + index for index in face.vertices) for face in mesh.loop_triangles)
        evaluated.to_mesh_clear()
    return BVHTree.FromPolygons(vertices, triangles, all_triangles=True)
