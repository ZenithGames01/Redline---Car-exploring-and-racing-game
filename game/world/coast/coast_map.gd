extends Control

const MAP_X := Vector2(-165.0, 950.0)
const MAP_Z := Vector2(-3745.0, 100.0)
const ROAD := Color("#d5b58a")
const CITY := Color("#8b9ba4")
const ACCENT := Color("#ff8968")
const FOUND := Color("#83d4cc")

var drive: Node3D


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#151f2c"))
	if drive == null or size.x <= 40.0 or size.y <= 28.0:
		return
	var points: PackedVector3Array = drive.route.points
	var explored: Dictionary = drive.progress.visited
	_draw_grid(explored)
	for index in range(points.size() - 1):
		var cell := CoastRoute.cell_id(CoastRoute.cell(points[index]))
		if explored.has(cell):
			draw_line(_map(points[index]), _map(points[index + 1]), ROAD, 3.0, true)
	var low := CoastRoute.LOOP_SOUTHWEST
	var high := CoastRoute.LOOP_NORTHEAST
	var loop := [low, Vector2(low.x, high.y), high, Vector2(high.x, low.y), low]
	for index in range(loop.size() - 1):
		var a: Vector2 = loop[index]
		var b: Vector2 = loop[index + 1]
		_reveal_line(Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y), explored)
	_draw_city(explored)
	for site: Dictionary in drive.route.sites:
		if drive.progress.discovered.has(site["id"]):
			var mark := _map(site["position"])
			var label: String = site["name"]
			var font := ThemeDB.fallback_font
			var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			var label_x := mark.x + 10.0
			if label_x + width > size.x - 5.0:
				label_x = mark.x - width - 10.0
			draw_circle(mark, 4.8, FOUND if site["garage"] else ACCENT)
			draw_string(font, Vector2(label_x, mark.y + 4.0), label,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#eeece7"))
	var location := _map(drive.car.position)
	if Rect2(Vector2.ZERO, size).has_point(location):
		var facing: Vector3 = -drive.car.global_basis.z
		var heading := Vector2(facing.x, facing.z).normalized()
		var across := Vector2(-heading.y, heading.x)
		draw_colored_polygon(PackedVector2Array([
			location + heading * 9, location - heading * 5 + across * 4.5,
			location - heading * 5 - across * 4.5,
		]), Color("#fff3df"))


func _draw_grid(explored: Dictionary) -> void:
	for column in range(-2, 8):
		for row in range(-30, 1):
			var corner := Vector3(column * CoastRoute.GRID, 0, (row + 1) * CoastRoute.GRID)
			var start := _map(corner)
			var end := _map(corner + Vector3(CoastRoute.GRID, 0, -CoastRoute.GRID))
			var region := Rect2(start, end - start).abs().intersection(Rect2(Vector2.ZERO, size))
			if not region.has_area():
				continue
			var key := CoastRoute.cell_id(Vector2i(column, row))
			var tint := Color("#2a3947") if explored.has(key) else Color("#1c2734")
			draw_rect(region, tint)
			draw_rect(region, Color("#3d4957"), false, 1.0)


func _draw_city(explored: Dictionary) -> void:
	for x in [-96, 96]:
		_reveal_line(Vector3(x, 0, 59), Vector3(x, 0, -350), explored)
	for z in [50, -48, -146, -244, -338]:
		_reveal_line(Vector3(-96, 0, z), Vector3(96, 0, z), explored)


func _reveal_line(start: Vector3, end: Vector3, explored: Dictionary) -> void:
	for index in range(20):
		var a := start.lerp(end, index / 20.0)
		var b := start.lerp(end, (index + 1) / 20.0)
		if explored.has(CoastRoute.cell_id(CoastRoute.cell(a))):
			draw_line(_map(a), _map(b), CITY, 1.7, true)


func _map(point: Vector3) -> Vector2:
	var normalized := Vector2(inverse_lerp(MAP_X.x, MAP_X.y, point.x),
		inverse_lerp(MAP_Z.x, MAP_Z.y, point.z))
	return Vector2(20, 14) + normalized * (size - Vector2(40, 28))
