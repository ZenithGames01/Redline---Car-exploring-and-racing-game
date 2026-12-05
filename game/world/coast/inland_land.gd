extends RefCounted

const SALT := Color("#c7bbb0")
const FOREST := Color("#50614e")
const VERGE := Color("#827b64")
const FOREST_WIDTH := 54.0
const GROUND_DROP := 0.24
const LOOP_HALF_WIDTH := 7.0


func build(land: Node3D, route: CoastRoute, kit: CoastKit) -> void:
	var flats := route.index_at_z(CoastRoute.FLATS)
	var pines := route.index_at_z(CoastRoute.PINES)
	var highway := route.index_at_z(CoastRoute.HIGHWAY)
	_ground(land, route, kit, route.legacy_end, flats, 44.0, VERGE, "grass")
	_ground(land, route, kit, flats, pines, 115.0, SALT, "sand")
	_ground(land, route, kit, pines, highway, FOREST_WIDTH, FOREST, "grass")
	_ground(land, route, kit, highway, route.points.size() - 1, 27.0, VERGE, "grass")
	_loop(land, kit)
	_details(land, route, kit, flats, pines, highway)
	_scenery(land, route)


func _ground(land: Node3D, route: CoastRoute, kit: CoastKit, first: int, last: int,
		width: float, tint: Color, surface: String) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(first, last):
		var a := route.points[index] - Vector3.UP * GROUND_DROP
		var b := route.points[index + 1] - Vector3.UP * GROUND_DROP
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
	# The two straight sections stop at the cross lanes, so corner faces never overlap.
	var run := a.y - b.y
	var span := b.x - a.x
	var lane_width := LOOP_HALF_WIDTH * 2.0
	var pack: RefCounted = land.scenery
	var has_decks: bool = pack.meshes.has("loop_straight") and pack.meshes.has("loop_link")
	for x in [a.x, b.x]:
		_asphalt(land, kit, Vector3(lane_width, 0.30, run - lane_width),
			Vector3(x, height - 0.15, center.y))
		if has_decks:
			_pack_deck(land, pack, "loop_straight", Vector3(x, height, center.y),
				run - lane_width, 0.0)
		for z in range(int(b.y) + 12, int(a.y) - 10, 16):
			var mark := kit.block(land, Vector3(0.12, 0.02, 7.0),
				Vector3(x, height + 0.012, z), CoastRoads.EDGE)
			if has_decks:
				pack.track(mark, false)
	for z in [a.y, b.y]:
		_asphalt(land, kit, Vector3(span + lane_width, 0.30, lane_width),
			Vector3(center.x, height - 0.15, z))
		if has_decks:
			_pack_deck(land, pack, "loop_link", Vector3(center.x, height, z),
				span + lane_width, PI * 0.5)
		for x in range(int(a.x) + 12, int(b.x) - 10, 16):
			if z != a.y or absf(x - a.x) > 15.0:
				var mark := kit.block(land, Vector3(7.0, 0.02, 0.12),
					Vector3(x, height + 0.012, z), CoastRoads.EDGE)
				if has_decks:
					pack.track(mark, false)
	_loop_rails(land, kit, a, b, height)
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


func _pack_deck(land: Node3D, pack: RefCounted, kind: String, center: Vector3,
		length: float, yaw: float) -> void:
	var tiles := ceili(length / 18.0)
	var size := length / tiles
	var heading := Vector3.BACK.rotated(Vector3.UP, yaw)
	for index in range(tiles):
		var at := center + heading * ((index + 0.5) * size - length * 0.5)
		at.y += 0.028
		var tile: MeshInstance3D = pack.place(land, kind, at,
			Vector3(2.0 * LOOP_HALF_WIDTH, 1.0, size), yaw)
		tile.set_meta("highway_deck", true)


func _loop_rails(land: Node3D, kit: CoastKit, near_corner: Vector2,
		far_corner: Vector2, height: float) -> void:
	var west := near_corner.x - 25.0
	var east := far_corner.x + 25.0
	var north := near_corner.y + 18.0
	var south := far_corner.y - 18.0
	var y := height + 0.20
	var tint := Color("#89939b")
	var rail_height := 0.84
	for x in [west, east]:
		kit.solid(land, Vector3(0.44, rail_height, north - south + 0.44),
			Vector3(x, y, (north + south) * 0.5), tint)
	kit.solid(land, Vector3(east - west, rail_height, 0.44),
		Vector3((east + west) * 0.5, y, south), tint)
	# Leave the apron open across the road and its shoulders.
	for span in [Vector2(west, near_corner.x - 14.0), Vector2(near_corner.x + 15.0, east)]:
		kit.solid(land, Vector3(span.y - span.x, rail_height, 0.44),
			Vector3((span.x + span.y) * 0.5, y, north), tint)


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
				at.y = _forest_ground(route, index, at)
				land._tree_at(land._detail_cell(at), at, rng)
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


func _forest_ground(route: CoastRoute, index: int, point: Vector3) -> float:
	var sample := Vector2(point.x, point.z)
	var ground := -INF
	# Use the same triangle diagonal as the terrain mesh. Inside bends may overlap.
	for segment in range(maxi(0, index - 5), mini(index + 6, route.points.size() - 1)):
		var left := route.points[segment] - route.right_at(segment) * FOREST_WIDTH
		var right := route.points[segment] + route.right_at(segment) * FOREST_WIDTH
		var next_left := route.points[segment + 1] - route.right_at(segment + 1) * FOREST_WIDTH
		var next_right := route.points[segment + 1] + route.right_at(segment + 1) * FOREST_WIDTH
		ground = maxf(ground, _triangle_height(sample, left, next_left, right))
		ground = maxf(ground, _triangle_height(sample, right, next_left, next_right))
	return (ground if is_finite(ground) else point.y) - GROUND_DROP


func _triangle_height(point: Vector2, a: Vector3, b: Vector3, c: Vector3) -> float:
	var origin := Vector2(a.x, a.z)
	var ab := Vector2(b.x, b.z) - origin
	var ac := Vector2(c.x, c.z) - origin
	var offset := point - origin
	var area := ab.cross(ac)
	if absf(area) < 0.0001:
		return -INF
	var u := offset.cross(ac) / area
	var v := ab.cross(offset) / area
	if minf(u, v) < -0.0001 or u + v > 1.0001:
		return -INF
	return a.y + (b.y - a.y) * u + (c.y - a.y) * v


func _scenery(land: Node3D, route: CoastRoute) -> void:
	var index := route.index_at_z(-2060.0)
	var point := route.points[index] + route.right_at(index) * 38.0 - Vector3.UP * GROUND_DROP
	land.scenery.place(land._detail_cell(point), "processing_plant", point,
		Vector3(24.0, 11.5, 26.0))
	index = route.index_at_z(-2390.0)
	point = route.points[index] - route.right_at(index) * 24.0 - Vector3.UP * GROUND_DROP
	land.scenery.place(land._detail_cell(point), "industrial_frame", point,
		Vector3(12.0, 7.8, 11.0), PI * 0.5)
