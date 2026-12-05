extends Node3D

# Ship one facade draw and one nearby detail draw per occupied map cell.
const FACADE := preload("res://world/coast/city_architecture.gdshader")
const CELL := 128.0
const SHELL_RADIUS := 6
const DETAIL_RADIUS := 2
const COLLISION_RADIUS := 2
const PALETTES := [
	[Color("#d1bfa6"), Color("#b29b8a"), Color("#ddd1bc"), Color("#b5b1a1")],
	[Color("#899eac"), Color("#bcbbb1"), Color("#849399"), Color("#a7afaa")],
	[Color("#b8886e"), Color("#d8bb98"), Color("#be9d89"), Color("#988a83")],
	[Color("#b0b6a4"), Color("#bbb2a7"), Color("#d1baab"), Color("#a3afae")],
]
const CANOPIES := [Color("#426363"), Color("#8e5347"), Color("#41576d"), Color("#a4804f")]

var building_count := 0
var _catalog: Dictionary[Vector2i, Array] = {}
var _live: Dictionary[Vector2i, Node3D] = {}
var _pending: Array[Vector2i] = []
var _origin := Vector2i(1000000, 1000000)
var _facade := ShaderMaterial.new()
var _trim := StandardMaterial3D.new()
var _ready_to_stream := false


func add_building(outline: PackedVector2Array, base_y: float, height: float, district: int,
		building_id: int) -> void:
	if outline.size() < 3 or height < 0.5:
		return
	if Geometry2D.is_polygon_clockwise(outline):
		outline = outline.duplicate()
		outline.reverse()
	var bounds := Rect2(outline[0], Vector2.ZERO)
	for corner in outline:
		bounds = bounds.expand(corner)
	var cell := Vector2i((bounds.get_center() / CELL).floor())
	if not _catalog.has(cell):
		_catalog[cell] = []
	_catalog[cell].append([outline, base_y, height, district, building_id, bounds])
	building_count += 1


func finish(parent: Node3D) -> void:
	name = "CityArchitecture"
	_facade.shader = FACADE
	_trim.vertex_color_use_as_albedo = true
	_trim.roughness = 0.72
	parent.add_child(self)
	_ready_to_stream = true


func set_night(enabled: bool) -> void:
	_facade.set_shader_parameter("night", float(enabled))


func set_high_detail(enabled: bool) -> void:
	_facade.set_shader_parameter("extra_detail", float(enabled))


func stream_at(at: Vector3) -> void:
	if not _ready_to_stream:
		return
	var next := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
	if next == _origin:
		return
	_origin = next
	_pending.clear()
	for key in _live.keys():
		if _range(key) > SHELL_RADIUS:
			var old := _live[key]
			remove_child(old)
			old.queue_free()
			_live.erase(key)
	for z in range(-SHELL_RADIUS, SHELL_RADIUS + 1):
		for x in range(-SHELL_RADIUS, SHELL_RADIUS + 1):
			var key := next + Vector2i(x, z)
			if not _catalog.has(key):
				continue
			if _live.has(key):
				var block := _live[key]
				var detail := block.get_node_or_null("StreetDetail") as Node3D
				if detail != null:
					detail.visible = _range(key) <= DETAIL_RADIUS
				if _range(key) > COLLISION_RADIUS and block.has_node("Walls"):
					var walls := block.get_node("Walls")
					block.remove_child(walls)
					walls.queue_free()
				if block.has_node("Buildings") and (_range(key) > DETAIL_RADIUS
						or block.has_node("Walls") and block.has_meta("detailed")):
					continue
			_pending.append(key)
	_pending.sort_custom(_closer_first)
	# The destination's walls must exist before a fast-traveled car can move.
	if _catalog.has(next):
		_build_cell(next, 0)
	set_process(not _pending.is_empty())


func _range(key: Vector2i) -> int:
	var delta := (key - _origin).abs()
	return maxi(delta.x, delta.y)


func _closer_first(a: Vector2i, b: Vector2i) -> bool:
	return (a - _origin).length_squared() < (b - _origin).length_squared()


func _process(_delta: float) -> void:
	if _origin.x == 1000000:
		var camera := get_viewport().get_camera_3d()
		if camera != null:
			stream_at(camera.global_position)
		return
	var deadline := Time.get_ticks_usec() + 2200
	while not _pending.is_empty():
		if _build_cell(_pending.front(), deadline):
			_pending.pop_front()
		if Time.get_ticks_usec() >= deadline:
			break
	set_process(not _pending.is_empty())


func _build_cell(key: Vector2i, deadline: int) -> bool:
	var origin := Vector2(key) * CELL
	var block := _live.get(key) as Node3D
	if block == null:
		block = Node3D.new()
		block.name = "Block_%d_%d" % [key.x, key.y]
		block.position = Vector3(origin.x, 0, origin.y)
		block.set_meta("building_count", _catalog[key].size())
		_live[key] = block
		add_child(block)
	if not block.has_node("Buildings"):
		if not _build_lots(block, key, origin, false, deadline):
			return false
	if _range(key) <= COLLISION_RADIUS and not block.has_node("Walls"):
		var visual := block.get_node_or_null("Buildings") as MeshInstance3D
		if visual != null:
			var walls := StaticBody3D.new()
			walls.name = "Walls"
			var shape := CollisionShape3D.new()
			shape.shape = visual.mesh.create_trimesh_shape()
			walls.add_child(shape)
			block.add_child(walls)
	# A zero budget is used for the destination wall during fast travel.
	if _range(key) <= DETAIL_RADIUS and not block.has_meta("detailed"):
		if deadline == 0:
			return false
		return _build_lots(block, key, origin, true, deadline)
	return true


func _build_lots(block: Node3D, key: Vector2i, origin: Vector2,
		detail: bool, deadline: int) -> bool:
	# Large North Beach blocks contain dozens of lots. Resume at a lot boundary
	# so a whole block of bay windows never monopolizes one graphics frame.
	var state_key := &"detail_work" if detail else &"shell_work"
	var work: Batch
	if block.has_meta(state_key):
		work = block.get_meta(state_key)
	else:
		work = Batch.new()
		block.set_meta(state_key, work)
	var lots: Array = _catalog[key]
	while work.next_lot < lots.size():
		var row: Array = lots[work.next_lot]
		if detail:
			_accents(work, row, origin)
		else:
			_shell(work, row, origin)
		work.next_lot += 1
		if deadline != 0 and Time.get_ticks_usec() >= deadline:
			return false
	if detail:
		var visual := _mount(block, "StreetDetail", work, _trim)
		if visual != null:
			visual.visibility_range_end = CELL * (DETAIL_RADIUS + 1)
		block.set_meta("detailed", true)
	else:
		_mount(block, "Buildings", work, _facade)
	block.remove_meta(state_key)
	return true


func _mount(block: Node3D, label: String, batch: Batch,
		finish_material: Material) -> MeshInstance3D:
	if batch.indices.is_empty():
		return null
	var item := MeshInstance3D.new()
	item.name = label
	item.mesh = batch.commit(finish_material)
	block.add_child(item)
	return item


func _family(height: float, district: int, seed_value: int) -> int:
	if height >= 58.0:
		return 1 if seed_value % 4 != 0 else 3
	if district == 0 and height < 25.0:
		return 2 if seed_value % 3 != 0 else 0
	if height > 25.0:
		return 3 if seed_value % 3 != 0 else 1
	return 0 if seed_value % 3 != 0 else 2


func _shell(batch: Batch, row: Array, origin: Vector2) -> void:
	var outline: PackedVector2Array = row[0]
	var base: float = row[1]
	var height: float = row[2]
	var seed_value := absi(int(row[4]) * 73 + int(row[3]) * 2971)
	var family := _family(height, row[3], seed_value)
	var paint: Color = PALETTES[family][posmod(seed_value / 7, 4)]
	var roof_color := Color("#7f827e").lerp(paint, 0.26)
	var marker := Vector2(family, posmod(seed_value, 509))
	var roof := Geometry2D.triangulate_polygon(outline)
	var roof_start := batch.verts.size()
	for p in outline:
		var at := p - origin
		batch.vertex(Vector3(at.x, base + height, at.y), Vector3.UP,
			at * 0.25, Vector2(4, marker.y), roof_color)
	for i in roof:
		batch.indices.append(roof_start + i)
	for i in outline.size():
		var a := outline[i] - origin
		var b := outline[(i + 1) % outline.size()] - origin
		var side := b - a
		var length := side.length()
		if length < 0.06:
			continue
		var facade_normal := Vector3(side.y, 0, -side.x) / length
		var bottom_a := Vector3(a.x, base, a.y)
		var bottom_b := Vector3(b.x, base, b.y)
		var bays := maxf(1.0, roundf(length / (3.15 if family == 1 else 3.5)))
		batch.quad(bottom_a, bottom_b, bottom_b + Vector3.UP * height, bottom_a + Vector3.UP * height,
			facade_normal, Vector2(bays, height), marker, paint)


func _accents(batch: Batch, row: Array, origin: Vector2) -> void:
	var outline: PackedVector2Array = row[0]
	var height: float = row[2]
	if height < 4.4:
		return
	var edge := 0
	var longest := 0.0
	for i in outline.size():
		var length := outline[i].distance_squared_to(outline[(i + 1) % outline.size()])
		if length > longest:
			longest = length
			edge = i
	if longest < 30.0:
		return
	var a := outline[edge] - origin
	var b := outline[(edge + 1) % outline.size()] - origin
	var center := (a + b) * 0.5
	var axis := Vector3(b.x - a.x, 0, b.y - a.y).normalized()
	var out := Vector3(axis.z, 0, -axis.x)
	var base: float = row[1]
	var at := Vector3(center.x, base, center.y)
	var seed_value := absi(int(row[4]) * 73 + int(row[3]) * 2971)
	var family := _family(height, row[3], seed_value)
	var width := sqrt(longest)
	var cap := Color("#c4bcae")
	var canopy: Color = CANOPIES[seed_value % CANOPIES.size()]
	var door_width := clampf(width * 0.36, 2.6, 8.4)
	# A projecting entrance, glazed door and frame give the street frontage depth.
	batch.box(at + Vector3.UP * 3.0 + out * 0.56, axis, Vector3(door_width, 0.23, 1.2), canopy)
	batch.box(at + Vector3.UP * 1.35 + out * 0.07, axis, Vector3(1.62, 2.7, 0.18), Color("#334650"))
	batch.box(at + Vector3.UP * 1.38 + out * 0.18, axis, Vector3(0.07, 2.6, 0.05), cap)
	if family == 2 and width >= 6.5 and height > 6.5:
		# Splayed bay front and flanking cheeks typical of older hillside blocks.
		var bay_width := minf(4.0, width * 0.48)
		var front := at + out * 0.78
		var bay_height := minf(6.2, height - 3.4)
		for band in [3.2, 3.2 + bay_height]:
			batch.box(front + Vector3.UP * band, axis, Vector3(bay_width + 0.32, 0.23, 1.5), cap)
		var bottom_left := front + out * 0.67 - axis * bay_width * 0.5 + Vector3.UP * 3.23
		var bottom_right := bottom_left + axis * bay_width
		var rise := Vector3.UP * bay_height
		var cheek := axis * 0.44
		batch.quad(bottom_left, bottom_right, bottom_right + rise, bottom_left + rise,
			out, Vector2.ONE, Vector2.ZERO, Color("#536976"))
		batch.quad(bottom_left - out * 1.45 - cheek, bottom_left, bottom_left + rise,
			bottom_left - out * 1.45 - cheek + rise, (out - axis).normalized(),
			Vector2.ONE, Vector2.ZERO, cap)
		batch.quad(bottom_right, bottom_right - out * 1.45 + cheek,
			bottom_right - out * 1.45 + cheek + rise, bottom_right + rise,
			(out + axis).normalized(), Vector2.ONE, Vector2.ZERO, cap)
		for offset in [-0.5, 0.0, 0.5]:
			batch.box(front + out * 0.69 + axis * bay_width * offset + Vector3.UP * (3.2 + bay_height * 0.5),
				axis, Vector3(0.09, bay_height, 0.08), cap)
		if bay_height > 4.8:
			batch.box(front + out * 0.69 + Vector3.UP * 6.2, axis, Vector3(bay_width, 0.18, 0.12), cap)
	elif family == 3 and width > 8.0:
		var balcony := clampf(width * 0.33, 3.0, 6.0)
		for floor_id in range(2, mini(9, floori(height / 3.2))):
			var level := at + Vector3.UP * (3.2 * floor_id) + out * 0.60
			batch.box(level, axis, Vector3(balcony, 0.20, 1.3), cap)
			batch.box(level + Vector3.UP * 0.61 + out * 0.59, axis,
				Vector3(balcony, 0.78, 0.09), Color("#778987"))
			for side in [-1.0, 1.0]:
				batch.box(level + Vector3.UP * 0.58 + axis * balcony * 0.5 * side, axis,
					Vector3(0.08, 0.74, 1.14), Color("#8a9691"))
	else:
		batch.box(at + Vector3.UP * (height - 0.18) + out * 0.05, axis, Vector3(width, 0.35, 0.36), cap)
	# Roof equipment sits inside the footprint, including on narrow and L-shaped lots.
	var bounds: Rect2 = row[5]
	var equipment := minf(4.4, minf(bounds.size.x, bounds.size.y) * 0.27)
	if height >= 9.0 and equipment > 1.35 and seed_value % 3 != 0:
		var middle := bounds.get_center()
		if _fits_roof(middle, outline, equipment * 0.68):
			var roof := Vector3(middle.x - origin.x, base + height, middle.y - origin.y)
			batch.box(roof + Vector3.UP * 0.64, Vector3.RIGHT, Vector3(equipment, 1.28, equipment * 0.78),
				Color("#919894"))
			batch.box(roof + Vector3.UP * 1.31, Vector3.RIGHT,
				Vector3(equipment * 1.04, 0.11, equipment * 0.84),
				Color("#677478"))


func _fits_roof(point: Vector2, polygon: PackedVector2Array, radius: float) -> bool:
	if not Geometry2D.is_point_in_polygon(point, polygon):
		return false
	for i in polygon.size():
		var p := Geometry2D.get_closest_point_to_segment(point, polygon[i],
			polygon[(i + 1) % polygon.size()])
		if point.distance_squared_to(p) < radius * radius:
			return false
	return true


class Batch:
	var next_lot := 0
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var meta := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	func vertex(p: Vector3, n: Vector3, st: Vector2, flag: Vector2, tint: Color) -> void:
		verts.append(p)
		normals.append(n)
		uv.append(st)
		meta.append(flag)
		colors.append(tint)

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3,
			extent: Vector2, flag: Vector2, tint: Color) -> void:
		var start := verts.size()
		vertex(a, n, Vector2.ZERO, flag, tint)
		vertex(b, n, Vector2(extent.x, 0.0), flag, tint)
		vertex(c, n, extent, flag, tint)
		vertex(d, n, Vector2(0.0, extent.y), flag, tint)
		indices.append_array(PackedInt32Array([start, start + 1, start + 2, start, start + 2, start + 3]))

	func box(center: Vector3, along: Vector3, size: Vector3, tint: Color) -> void:
		var across := Vector3(along.z, 0, -along.x)
		var x := along * size.x * 0.5
		var z := across * size.z * 0.5
		var y := Vector3.UP * size.y * 0.5
		var a := center - x + z - y
		var b := center + x + z - y
		var c := center + x - z - y
		var d := center - x - z - y
		var top := y * 2.0
		quad(a, b, b + top, a + top, across, Vector2.ONE, Vector2.ZERO, tint)
		quad(b, c, c + top, b + top, along, Vector2.ONE, Vector2.ZERO, tint)
		quad(c, d, d + top, c + top, -across, Vector2.ONE, Vector2.ZERO, tint)
		quad(d, a, a + top, d + top, -along, Vector2.ONE, Vector2.ZERO, tint)
		quad(a + top, b + top, c + top, d + top, Vector3.UP, Vector2.ONE, Vector2.ZERO, tint)
		quad(d, c, b, a, Vector3.DOWN, Vector2.ONE, Vector2.ZERO, tint)

	func commit(finish_material: Material) -> ArrayMesh:
		var buffers := []
		buffers.resize(Mesh.ARRAY_MAX)
		buffers[Mesh.ARRAY_VERTEX] = verts
		buffers[Mesh.ARRAY_NORMAL] = normals
		buffers[Mesh.ARRAY_TEX_UV] = uv
		buffers[Mesh.ARRAY_TEX_UV2] = meta
		buffers[Mesh.ARRAY_COLOR] = colors
		buffers[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, buffers)
		mesh.surface_set_material(0, finish_material)
		return mesh
