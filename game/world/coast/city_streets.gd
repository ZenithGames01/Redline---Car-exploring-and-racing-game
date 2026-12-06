extends RefCounted
## Batches the source street silhouettes into drivable, weather-responsive blocks.

const ROAD_FINISH := preload("res://world/coast/city_streets_asphalt.gdshader")
const PAVING_FINISH := preload("res://world/coast/city_streets_paving.gdshader")
const FIXTURES := preload("res://world/coast/city_streets_fixtures.gd")
const INDEX := preload("res://world/coast/city_streets_index.gd")
const CELL := 128.0
const WALK := 1.35
const KERB := 0.095
const PAINT_LIFT := Vector3.UP * 0.052

class Batch:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()

	func face(a: Vector3, b: Vector3, c: Vector3) -> void:
		points.append(a)
		points.append(b)
		points.append(c)
		var normal := (c - a).cross(b - a).normalized()
		normals.append(normal)
		normals.append(normal)
		normals.append(normal)

	func top(a: Vector3, b: Vector3, c: Vector3) -> void:
		if (b - a).cross(c - a).y > 0.0:
			face(a, c, b)
		else:
			face(a, b, c)

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
		top(a, b, c)
		top(a, c, d)

	func textured(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tex: Rect2) -> void:
		var t0 := tex.position
		var t1 := Vector2(tex.end.x, tex.position.y)
		var t2 := tex.end
		var t3 := Vector2(tex.position.x, tex.end.y)
		if (b - a).cross(c - a).y > 0.0:
			face(a, c, b)
			face(a, d, c)
			uv.append_array(PackedVector2Array([t0, t2, t1, t0, t3, t2]))
		else:
			face(a, b, c)
			face(a, c, d)
			uv.append_array(PackedVector2Array([t0, t1, t2, t0, t2, t3]))

	func mesh(material: Material) -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		if not uv.is_empty():
			arrays[Mesh.ARRAY_TEX_UV] = uv
		var result := ArrayMesh.new()
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		result.surface_set_material(0, material)
		return result

class Block:
	var asphalt := Batch.new()
	var paving := Batch.new()
	var white := Batch.new()
	var rails := Batch.new()
	var lamps: Array[Transform3D] = []

var _blocks: Dictionary[Vector2i, Block] = {}
var _sources: Array[INDEX] = []
var _active: Dictionary[Vector2i, Node3D] = {}
var _queue: Array[Vector2i] = []
var _openings: Array[PackedVector2Array] = []
var _last_visit := Vector2i(9999999, 9999999)
var _streets: Node3D
var _road := ShaderMaterial.new()
var _walk := ShaderMaterial.new()
var _fixtures := FIXTURES.new()
var _white := StandardMaterial3D.new()
var _metal := StandardMaterial3D.new()

func _init() -> void:
	_road.shader = ROAD_FINISH
	_walk.shader = PAVING_FINISH
	_white.albedo_color = Color("#d6d3bd")
	_white.roughness = 0.83
	_metal.albedo_color = Color("#87949a")
	_metal.metallic = 0.48
	_metal.roughness = 0.55

func add_tile(data: Dictionary, to_world: Callable) -> void:
	var source := INDEX.new()
	source.build(data, to_world, CELL)
	_sources.append(source)

func _cell(point: Vector3) -> Block:
	var key := Vector2i(floori(point.x / CELL), floori(point.z / CELL))
	if not _blocks.has(key):
		_blocks[key] = Block.new()
	return _blocks[key]

# Cut at the same X, Z and diagonal lines as the terrain triangulation.
# Each resulting section is planar, so road triangles sit exactly on grade.
func _drape(batch: Batch, a: Vector3, b: Vector3, c: Vector3, grid: float,
		project: Callable) -> void:
	var polygon := PackedVector2Array([Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)])
	_project_polygon(batch, polygon, grid, project)

func _project_polygon(batch: Batch, polygon: PackedVector2Array, grid: float,
		project: Callable) -> void:
	for axis in [Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
		var low := INF
		var high := -INF
		var origin: float = 1300.0 * (axis.x + axis.y)
		for point in polygon:
			var value: float = point.dot(axis) + origin
			low = minf(low, value)
			high = maxf(high, value)
		var cut := (floorf((low + 0.015) / grid) + 1.0) * grid
		if cut >= high - 0.015:
			continue
		var front := PackedVector2Array()
		var back := PackedVector2Array()
		var previous := polygon[-1]
		var side: float = previous.dot(axis) + origin - cut
		for current in polygon:
			var next: float = current.dot(axis) + origin - cut
			if (side < 0.0 and next > 0.0) or (next < 0.0 and side > 0.0):
				var crossing := previous.lerp(current, side / (side - next))
				back.append(crossing)
				front.append(crossing)
			if next <= 0.0:
				back.append(current)
			if next >= 0.0:
				front.append(current)
			previous = current
			side = next
		if front.size() >= 3:
			_project_polygon(batch, front, grid, project)
		if back.size() >= 3:
			_project_polygon(batch, back, grid, project)
		return
	var first := _ground(polygon[0], project)
	var prev := _ground(polygon[1], project)
	for i in range(2, polygon.size()):
		var next := _ground(polygon[i], project)
		if absf((prev - first).cross(next - first).y) > 0.0001:
			batch.top(first, prev, next)
		prev = next

func _at_opening(p: Vector3) -> bool:
	var point := Vector2(p.x, p.z)
	for opening in _openings:
		if point.distance_squared_to(opening[0]) <= 780.0 and Geometry2D.is_point_in_polygon(
				point, opening):
			return true
	return false

func _walk_edge(a: Vector2, b: Vector2, m0: Vector2, m1: Vector2, along: float,
		length: float, to_world: Callable, block: Block) -> void:
	var steps := maxi(1, ceili(length / 5.0))
	var start := _walk_section(a, m0, to_world)
	for step in range(1, steps + 1):
		var t := float(step) / steps
		var end := _walk_section(a.lerp(b, t), m0.lerp(m1, t), to_world)
		if _at_opening((start[0] + end[0]) * 0.5):
			start = end
			continue
		var surface := block.paving
		var u := along + length * (step - 1) / steps
		var interval := length / steps
		surface.textured(start[0], end[0], end[1], start[1], Rect2(u, 0, interval, 0.15))
		surface.textured(start[1], end[1], end[2], start[2], Rect2(u, 0.15, interval, WALK - 0.15))
		start = end

func _walk_section(p: Vector2, side: Vector2, to_world: Callable) -> PackedVector3Array:
	var edge := _ground(p, to_world)
	var flat := _ground(p + side * WALK, to_world)
	var lip := edge.lerp(flat, 0.15 / WALK) + Vector3.UP * KERB
	return PackedVector3Array([edge, lip, flat + Vector3.UP * KERB])

func _light_edge(a: Vector2, b: Vector2, along: float, length: float, to_world: Callable,
		block: Block) -> void:
	var phase := 31.0
	var next := ceilf((along - phase) / 67.0) * 67.0 + phase
	while next < along + length:
		var p := a.lerp(b, (next - along) / length)
		var direction := (b - a).normalized()
		var side := Vector2(direction.y, -direction.x)
		var at := _ground(p + side * 0.89, to_world) + Vector3.UP * KERB
		var edge := _ground(p, to_world)
		var facing := Vector3(edge.x - at.x, 0, edge.z - at.z).normalized()
		if facing.length_squared() > 0.5 and not _at_opening(at):
			block.lamps.append(Transform3D(Basis.looking_at(facing), at))
		next += 67.0

func _ground(p: Vector2, to_world: Callable) -> Vector3:
	return to_world.call(Vector3(p.x, 0, p.y))

func add_connector(points: PackedVector3Array, width: float, barriers := false) -> void:
	if points.size() < 2:
		return
	var side := PackedVector3Array()
	for i in points.size():
		var prev := points[maxi(0, i - 1)]
		var next := points[mini(points.size() - 1, i + 1)]
		side.append(Vector3(next.z - prev.z, 0, prev.x - next.x).normalized())
	for tip: int in [0, points.size() - 1]:
		var edge := Vector2(points[tip].x, points[tip].z)
		var adjacent := points[1] if tip == 0 else points[-2]
		var inward := (Vector2(adjacent.x, adjacent.z) - edge).normalized()
		var normal := inward.orthogonal() * (width * 0.5 + 0.9)
		var inside := edge + inward * 12.0
		var outside := edge - inward * 7.0
		_openings.append(PackedVector2Array([
			inside + normal, inside - normal, outside - normal, outside + normal]))
	var walked := 0.0
	for i in range(1, points.size()):
		var a := points[i - 1]
		var b := points[i]
		var left := side[i - 1] * width * 0.5
		var right := side[i] * width * 0.5
		var block := _cell((a + b) * 0.5)
		block.asphalt.quad(a - left, a + left, b + right, b - right)
		var length := a.distance_to(b)
		if length < 0.01:
			continue
		for shoulder in [-1.0, 1.0]:
			var source: Vector3 = a + left * shoulder
			var dest: Vector3 = b + right * shoulder
			if barriers:
				var up := Vector3.UP * 0.82
				var normal0: Vector3 = side[i - 1] * shoulder * 0.24
				var normal1: Vector3 = side[i] * shoulder * 0.24
				block.rails.face(source, dest + up, dest)
				block.rails.face(source, source + up, dest + up)
				block.rails.quad(source + up, dest + up, dest + up + normal1, source + up + normal0)
			var stripe0: Vector3 = source - side[i - 1] * shoulder * 0.35 + PAINT_LIFT
			var stripe1: Vector3 = dest - side[i] * shoulder * 0.35 + PAINT_LIFT
			block.white.quad(stripe0, stripe1, stripe1 - side[i] * shoulder * 0.13,
					stripe0 - side[i - 1] * shoulder * 0.13)
		var cursor := floorf(walked / 9.0) * 9.0 - walked
		while cursor < length:
			var begin := maxf(0.0, cursor)
			var end := minf(length, cursor + 3.0)
			if end > begin:
				var p := a.lerp(b, begin / length) + PAINT_LIFT
				var q := a.lerp(b, end / length) + PAINT_LIFT
				var width_axis := side[i] * 0.087
				block.white.quad(p - width_axis, p + width_axis, q + width_axis, q - width_axis)
			cursor += 9.0
		walked += length

func finish(parent: Node3D) -> void:
	_streets = Node3D.new()
	_streets.name = "CityStreets"
	parent.add_child(_streets)
	for key: Vector2i in _blocks:
		_install_block(_blocks[key], "Connector_%d_%d" % [key.x, key.y])
	_blocks.clear()

func _install_block(content: Block, label: String) -> Node3D:
	var block := Node3D.new()
	block.name = label
	_streets.add_child(block)
	_install(block, content.asphalt, _road, "Street", "asphalt", 1400.0)
	_install(block, content.paving, _walk, "Sidewalk", "concrete", 455.0)
	_install(block, content.white, _white, "Markings", "", 330.0)
	_install(block, content.rails, _metal, "Barrier", "concrete", 650.0)
	_fixtures.install(block, content.lamps)
	return block

func _bake(key: Vector2i) -> void:
	if _active.has(key):
		return
	var block := Block.new()
	for source in _sources:
		if not source.cells.has(key):
			continue
		var cell = source.cells[key]
		var project := source.to_world
		var triangles: PackedVector3Array = cell.triangles
		for i in range(0, triangles.size(), 3):
			var a := triangles[i]
			var b := triangles[i + 1]
			var c := triangles[i + 2]
			_drape(block.asphalt, a, b, c, source.grid_step, project)
		for i in cell.sidewalk_distance.size():
			var a: Vector2 = cell.sidewalk_points[i * 2]
			var b: Vector2 = cell.sidewalk_points[i * 2 + 1]
			var route: Vector3 = cell.sidewalk_distance[i]
			_walk_edge(a, b, cell.sidewalk_miters[i * 2], cell.sidewalk_miters[i * 2 + 1],
					route.x, route.y, project, block)
			if route.z >= 145.0:
				_light_edge(a, b, route.x, route.y, project, block)
		for i in range(0, cell.paint_points.size(), 2):
			var p: Vector2 = cell.paint_points[i]
			var q: Vector2 = cell.paint_points[i + 1]
			var direction := (q - p).normalized()
			var right := Vector2(direction.y, -direction.x) * 0.085
			var wp := _ground(p, project) + PAINT_LIFT
			var wq := _ground(q, project) + PAINT_LIFT
			if _at_opening((wp + wq) * 0.5):
				continue
			var wr := _ground(p + right, project) + PAINT_LIFT - wp
			block.white.quad(wp - wr, wp + wr, wq + wr, wq - wr)
	_active[key] = _install_block(block, "CityBlock_%d_%d" % [key.x, key.y])

func stream_at(point: Vector3) -> void:
	if not is_instance_valid(_streets):
		return
	var flat := Vector2(point.x, point.z)
	var visit := Vector2i((flat / 32.0).floor())
	if visit != _last_visit:
		_last_visit = visit
		_recenter(flat)
	if not _queue.is_empty():
		_bake(_queue.pop_back())

func prime(point: Vector3) -> void:
	stream_at(point)

func _recenter(point: Vector2) -> void:
	_queue.clear()
	var center := Vector2i((point / CELL).floor())
	for key: Vector2i in _active.keys():
		var delta := (key - center).abs()
		if maxi(delta.x, delta.y) <= 4:
			continue
		_active[key].queue_free()
		_active.erase(key)
	for x in range(-3, 4):
		for z in range(-3, 4):
			var key := center + Vector2i(x, z)
			if _active.has(key):
				continue
			var exists := false
			for source in _sources:
				if source.cells.has(key):
					exists = true
					break
			if not exists:
				continue
			var start := Vector2(key) * CELL
			var nearest := point.clamp(start, start + Vector2.ONE * CELL)
			if nearest.distance_squared_to(point) <= 90.0 * 90.0:
				_bake(key)
			else:
				_queue.append(key)
	_queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var pa := (Vector2(a) + Vector2(0.5, 0.5)) * CELL
		var pb := (Vector2(b) + Vector2(0.5, 0.5)) * CELL
		return pa.distance_squared_to(point) > pb.distance_squared_to(point))

func _install(parent: Node3D, batch: Batch, mat: Material, label: String, kind: String,
		distance: float) -> void:
	if batch.points.is_empty():
		return
	var draw := MeshInstance3D.new()
	draw.name = label
	draw.mesh = batch.mesh(mat)
	draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	draw.visibility_range_end = distance
	parent.add_child(draw)
	if not kind.is_empty():
		var body := StaticBody3D.new()
		body.name = label + "Collision"
		body.set_meta("surface", kind)
		var collider := CollisionShape3D.new()
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(batch.points)
		shape.backface_collision = label == "Barrier"
		collider.shape = shape
		body.add_child(collider)
		parent.add_child(body)

func set_conditions(high: bool, wet: bool, snow: bool, night := false) -> void:
	_road.set_shader_parameter("detail", high)
	_road.set_shader_parameter("wetness", float(wet))
	_road.set_shader_parameter("snow", float(snow))
	_walk.set_shader_parameter("wetness", float(wet))
	_fixtures.set_night(night)
