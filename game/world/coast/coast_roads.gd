class_name CoastRoads
extends RefCounted

const ASPHALT := Color("#323945")
const GRAVEL := Color("#7d6857")
const EDGE := Color("#ddded2")
const CENTRE := Color("#e6b35d")

var kit: CoastKit
var route: CoastRoute


func build(parent: Node3D) -> void:
	var pine := route.index_at_z(CoastRoute.PINES)
	var highway := route.index_at_z(CoastRoute.HIGHWAY)
	_paved(parent, 0, pine)
	kit.surface(parent, _strip(-CoastRoute.ROAD_HALF, CoastRoute.ROAD_HALF, 0.0,
		pine, highway), GRAVEL, "gravel")
	_paved(parent, highway, route.points.size() - 1)
	for side in [-1, 1]:
		kit.surface(parent, _barriers(side), Color("#9da8b1"), "concrete")

	for x in [-96.0, 96.0]:
		var lane := kit.solid(parent, Vector3(12, 0.3, 412), Vector3(x, -0.178, -146), ASPHALT)
		lane.set_meta("surface", "asphalt")
	for z in [50, -48, -146, -244, -338]:
		var cross := kit.solid(
			parent, Vector3(202, 0.25, 12), Vector3(0, -0.145, z), ASPHALT
		)
		cross.set_meta("surface", "asphalt")
		for x in range(-90, 92, 12):
			if abs(x) > 13:
				kit.block(parent, Vector3(4.5, 0.019, 0.15), Vector3(x, -0.005, z), EDGE)
	kit.sign(parent, "HARBOR CITY   /   NORTH QUAY", Vector3(-9, 0, 8), 12.6, Color("#873b35"))
	kit.sign(parent, "SWITCHBACK PASS  ↑", Vector3(10, 0, -354), 9.4, Color("#27574f"))


func _paved(parent: Node3D, first: int, last: int) -> void:
	kit.surface(parent, _strip(-CoastRoute.ROAD_HALF, CoastRoute.ROAD_HALF, 0.0,
		first, last), ASPHALT, "asphalt")
	for side in [-1, 1]:
		var edge: float = side * 6.1
		kit.surface(parent, _strip(edge - 0.095, edge + 0.095, 0.019, first, last), EDGE)
	kit.surface(parent, _strip(-0.13, 0.13, 0.018, first, last, true), CENTRE)


func _strip(left: float, right: float, lift: float, first: int, last: int,
		dashed := false) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(first, last):
		if dashed and index % 3 != 0:
			continue
		var a := route.points[index] + Vector3.UP * lift
		var b := route.points[index + 1] + Vector3.UP * lift
		var axis_a := route.right_at(index)
		var axis_b := route.right_at(index + 1)
		_quad(tool, a + axis_a * left, a + axis_a * right, b + axis_b * right, b + axis_b * left, true)
	tool.generate_normals()
	return tool.commit()


func _barriers(side: int) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(route.index_at_z(CoastRoute.PINES)):
		if route.points[index].z > -497.0 or _garage_opening(index, side):
			continue
		if route.points[index].z < -1950.0 and route.points[index].z > -2420.0:
			continue
		var a := route.points[index] + route.right_at(index) * side * 6.85
		var b := route.points[index + 1] + route.right_at(index + 1) * side * 6.85
		var offset_a := route.right_at(index) * side * 0.19
		var offset_b := route.right_at(index + 1) * side * 0.19
		var top := Vector3.UP * 0.64
		_quad(tool, a, b, b + top, a + top, side == -1)
		_quad(tool, a + top, b + top, b + top + offset_b, a + top + offset_a, side == 1)
		_quad(tool, a + offset_a, b + offset_b, b + offset_b + top, a + offset_a + top, side == 1)
	tool.generate_normals()
	return tool.commit()


func _garage_opening(index: int, side: int) -> bool:
	if side < 0:
		return false
	for site in route.sites:
		if site["garage"] and absf(route.distances[index] - route.distances[site["index"]]) < 16.0:
			return true
	return false


func _quad(
	tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, flip := false
) -> void:
	var vertices := [a, d, c, a, c, b] if flip else [a, b, c, a, c, d]
	for point: Vector3 in vertices:
		tool.add_vertex(point)
