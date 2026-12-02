extends RefCounted

const SALT := Color("#c7bbb0")
const FOREST := Color("#50614e")
const VERGE := Color("#827b64")


func build(land: Node3D, route: CoastRoute, kit: CoastKit) -> void:
	var flats := route.index_at_z(CoastRoute.FLATS)
	var pines := route.index_at_z(CoastRoute.PINES)
	var highway := route.index_at_z(CoastRoute.HIGHWAY)
	_ground(land, route, kit, route.legacy_end, flats, 44.0, VERGE, "grass")
	_ground(land, route, kit, flats, pines, 115.0, SALT, "sand")
	_ground(land, route, kit, pines, highway, 54.0, FOREST, "grass")
	_ground(land, route, kit, highway, route.points.size() - 1, 27.0, VERGE, "grass")
	_loop(land, kit)
	_details(land, route, kit, flats, pines, highway)
	_scenery(land, route)


func _ground(land: Node3D, route: CoastRoute, kit: CoastKit, first: int, last: int,
		width: float, tint: Color, surface: String) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(first, last):
		var a := route.points[index] - Vector3.UP * 0.24
		var b := route.points[index + 1] - Vector3.UP * 0.24
		var edge_a := route.right_at(index) * width
		var edge_b := route.right_at(index + 1) * width
		for vertex in [a - edge_a, b - edge_b, a + edge_a,
				a + edge_a, b - edge_b, b + edge_b]:
			tool.add_vertex(vertex)
	tool.generate_normals()
	kit.surface(land, tool.commit(), tint, surface)


func _loop(land: Node3D, kit: CoastKit) -> void:
	var a := CoastRoute.LOOP_SOUTHWEST
	var b := CoastRoute.LOOP_NORTHEAST
	var center := (a + b) * 0.5
	var height := CoastRoute.LOOP_HEIGHT
	var deck := kit.solid(land, Vector3(b.x - a.x + 56, 3, a.y - b.y + 43),
		Vector3(center.x, height - 1.79, center.y), VERGE)
	deck.set_meta("surface", "grass")
	for x in [a.x, b.x]:
		_asphalt(land, kit, Vector3(14, 0.3, a.y - b.y + 14),
			Vector3(x, height - 0.15, center.y))
	for z in [a.y, b.y]:
		_asphalt(land, kit, Vector3(b.x - a.x + 14, 0.3, 14),
			Vector3(center.x, height - 0.15, z))
		for x in range(int(a.x) + 12, int(b.x) - 10, 16):
			kit.block(land, Vector3(7.0, 0.02, 0.12),
				Vector3(x, height + 0.012, z), CoastRoads.EDGE)
	var towers := Color("#457080")
	for x in [a.x + 36.0, center.x, b.x - 36.0]:
		kit.solid(land, Vector3(12, 7, 8), Vector3(x, height + 3.0, a.y - 23.0), towers)
	for step in range(3):
		kit.block(land, Vector3(72.0, 0.9 + step * 0.85, 13.0),
			Vector3(center.x, height + 0.3 + step * 0.42, b.y + 32.0 + step * 12.0),
			Color("#586576").lightened(step * 0.07))
	for lane in [-1.0, 1.0]:
		var column := Vector3(center.x + lane * 8.4, height + 3.6, a.y)
		kit.block(land, Vector3(0.65, 7.2, 0.65), column, towers)
	kit.block(land, Vector3(17.5, 0.78, 0.88),
		Vector3(center.x, height + 7.2, a.y), towers)
	kit.sign(land, "OLD HIGHWAY LOOP", Vector3(center.x, height, a.y - 9.0),
		11.6, Color("#633e39"))


func _asphalt(land: Node3D, kit: CoastKit, dimensions: Vector3, at: Vector3) -> void:
	var tile := kit.solid(land, dimensions, at, CoastRoads.ASPHALT)
	tile.set_meta("surface", "asphalt")


func _details(land: Node3D, route: CoastRoute, kit: CoastKit, flats: int, pines: int,
		highway: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 851195
	for index in range(pines + 2, highway, 3):
		for side in [-1.0, 1.0]:
			for band in [15.0, 24.0, 39.0]:
				var at: Vector3 = route.points[index] + route.right_at(index) * side * band
				at += route.forward_at(index) * rng.randf_range(-3.0, 3.0)
				land._tree_at(land._detail_cell(at), at - Vector3.UP * 0.25, rng)
	for index in range(flats, pines, 18):
		var point := route.points[index] + route.right_at(index) * 18.0
		kit.block(land._detail_cell(point), Vector3(0.37, 2.8, 0.37),
			point + Vector3.UP * 1.2, Color("#db7347"))
	for station in [-2040.0, -2210.0, -2360.0]:
		var index := route.index_at_z(station)
		var at := route.points[index] + route.right_at(index) * -16.0
		var parent: Node3D = land._detail_cell(at)
		kit.block(parent, Vector3(0.19, 6.1, 0.19), at + Vector3.UP * 2.8, Color("#536370"))
		for band in range(4):
			var fabric := Color("#e06335") if band % 2 == 0 else Color("#f2d8ae")
			kit.block(parent, Vector3(0.46, 0.39, 0.59 - band * 0.084),
				at + Vector3(0.30 + band * 0.44, 5.85 - band * 0.16, 0.0), fabric)
	var signs := {flats: "SALT FLATS", pines: "PINE VALLEY", highway: "OLD HIGHWAY"}
	for index: int in signs:
		var shoulder := route.points[index] + route.right_at(index) * 8.5
		kit.sign(land, signs[index], shoulder, 8.0, Color("#355d64"))


func _scenery(land: Node3D, route: CoastRoute) -> void:
	var index := route.index_at_z(-2060.0)
	var point := route.points[index] + route.right_at(index) * 38.0 - Vector3.UP * 0.24
	land.scenery.place(land._detail_cell(point), "processing_plant", point,
		Vector3(24.0, 11.5, 26.0))
	index = route.index_at_z(-2390.0)
	point = route.points[index] - route.right_at(index) * 24.0 - Vector3.UP * 0.24
	land.scenery.place(land._detail_cell(point), "industrial_frame", point,
		Vector3(12.0, 7.8, 11.0), PI * 0.5)
