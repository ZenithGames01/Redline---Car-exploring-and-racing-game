extends RefCounted
## Spatial lookup in source coordinates. Long source primitives are divided
## once, so their baked contacts are available ahead of the moving car.

class Cell:
	var triangles := PackedVector3Array()
	var sidewalk_points := PackedVector2Array()
	var sidewalk_miters := PackedVector2Array()
	var sidewalk_distance := PackedVector3Array()
	var paint_points := PackedVector2Array()

var cells: Dictionary[Vector2i, Cell] = {}
var to_world: Callable
var grid_step: float
var _cell_size: float
var _transform: Transform2D

func build(tile: Dictionary, project: Callable, size: float) -> void:
	to_world = project
	_cell_size = size
	grid_step = float(tile["size"]) / (int(tile["grid_size"]) - 1)
	var origin: Vector3 = project.call(Vector3.ZERO)
	var east: Vector3 = project.call(Vector3.RIGHT)
	var south: Vector3 = project.call(Vector3.BACK)
	_transform = Transform2D(Vector2(east.x - origin.x, east.z - origin.z),
			Vector2(south.x - origin.x, south.z - origin.z), Vector2(origin.x, origin.z))
	var src: Dictionary = tile["road_mesh"]
	var numbers := PackedFloat32Array(src["vertices"])
	var vertices := PackedVector3Array()
	vertices.resize(floori(numbers.size() / 3.0))
	for i in vertices.size():
		vertices[i] = Vector3(numbers[3 * i], numbers[3 * i + 1], numbers[3 * i + 2])
	var idx := PackedInt32Array(src["indices"])
	for i in range(0, idx.size(), 3):
		_triangle(vertices[idx[i]], vertices[idx[i + 1]], vertices[idx[i + 2]])
	for flat: Array in tile.get("curbs", []):
		_sidewalk(_path(flat), float(tile["size"]) * 0.5)
	var roads: Array = tile.get("roads", [])
	var widths: Array = tile.get("widths", [])
	for i in mini(roads.size(), widths.size()):
		var width := float(widths[i])
		if width >= 5.6:
			_paint(_path(roads[i]), width)

func _at(p: Vector2) -> Cell:
	var world := _transform * p
	var key := Vector2i(floori(world.x / _cell_size), floori(world.y / _cell_size))
	if not cells.has(key):
		cells[key] = Cell.new()
	return cells[key]

func _triangle(a: Vector3, b: Vector3, c: Vector3) -> void:
	var ab := a.distance_squared_to(b)
	var bc := b.distance_squared_to(c)
	var ca := c.distance_squared_to(a)
	var limit := _cell_size * _cell_size * 0.16
	var extent := maxf(ab, maxf(bc, ca))
	if extent <= limit:
		var batch := _at(Vector2(a.x + b.x + c.x, a.z + b.z + c.z) / 3.0)
		batch.triangles.append(a)
		batch.triangles.append(b)
		batch.triangles.append(c)
	elif ab == extent:
		var mid := (a + b) * 0.5
		_triangle(a, mid, c)
		_triangle(mid, b, c)
	elif bc == extent:
		_triangle(b, c, a)
	else:
		_triangle(c, a, b)

func _path(flat: Array) -> PackedVector2Array:
	var ring := PackedVector2Array()
	ring.resize(floori(flat.size() / 2.0))
	for i in ring.size():
		ring[i] = Vector2(flat[i * 2], flat[i * 2 + 1])
	return ring

func _sidewalk(ring: PackedVector2Array, half: float) -> void:
	if ring.size() < 3:
		return
	var miters := PackedVector2Array()
	var perimeter := 0.0
	var area := 0.0
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		var ahead := b - a
		perimeter += ahead.length()
		area += a.cross(b)
		var before := a - ring[posmod(i - 1, ring.size())]
		var bisector := (before.normalized() + ahead.normalized()).normalized()
		miters.append(Vector2(bisector.y, -bisector.x)
				/ maxf(0.55, bisector.dot(ahead.normalized())))
	# The source also contains tiny slits between triangulated strips. There is
	# no space for a footway in these gaps, or on cuts at the source tile bounds.
	if absf(area) < maxf(36.0, perimeter * 1.4):
		return
	var along := 0.0
	for i in ring.size():
		var j := (i + 1) % ring.size()
		var a := ring[i]
		var b := ring[j]
		var length := a.distance_to(b)
		if length >= 0.05 and not _cuts_boundary(a, b, half):
			var count := maxi(1, ceili(length / 45.0))
			for k in count:
				var start := float(k) / count
				var end := float(k + 1) / count
				var p := a.lerp(b, start)
				var q := a.lerp(b, end)
				var batch := _at((p + q) * 0.5)
				batch.sidewalk_points.append(p)
				batch.sidewalk_points.append(q)
				batch.sidewalk_miters.append(miters[i].lerp(miters[j], start))
				batch.sidewalk_miters.append(miters[i].lerp(miters[j], end))
				batch.sidewalk_distance.append(Vector3(along + length * start, length / count,
						perimeter))
		along += length

func _cuts_boundary(a: Vector2, b: Vector2, half: float) -> bool:
	for axis in 2:
		if absf(a[axis]) >= half - 6.0 and absf(b[axis]) >= half - 6.0 \
				and signf(a[axis]) == signf(b[axis]):
			return true
	return false

func _paint(path: PackedVector2Array, width: float) -> void:
	var total := 0.0
	for j in range(1, path.size()):
		total += path[j].distance_to(path[j - 1])
	var traveled := 0.0
	for j in range(1, path.size()):
		var a := path[j - 1]
		var b := path[j]
		var length := a.distance_to(b)
		var cursor := ceilf(maxf(traveled, width) / 9.0) * 9.0 - traveled
		var end := minf(length, total - width - traveled)
		var direction := (b - a).normalized()
		while cursor + 2.8 <= end:
			var p := a + direction * cursor
			var q := p + direction * 2.8
			var batch := _at((p + q) * 0.5)
			batch.paint_points.append(p)
			batch.paint_points.append(q)
			cursor += 9.0
		traveled += length
