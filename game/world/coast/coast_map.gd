extends Control

const LEGACY_REGION := Rect2(-165, -3745, 1115, 3845)
const ROAD := Color("#ebc18d")
const STREET := Color("#b1c0bf")
const ACCENT := Color("#ed9779")
const FOUND := Color("#8cd6c7")

var drive: Node3D
var street_view := true
var _view := Rect2()
var _scale := 1.0
var _occupied: Array[Rect2] = []


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#18262e"))
	if drive == null or size.x <= 40.0 or size.y <= 40.0:
		return
	var car_at := Vector2(drive.car.position.x, drive.car.position.z)
	var city: Node3D = drive.land.city
	var bounds: Rect2 = city.map_bounds().merge(LEGACY_REGION)
	var extent := bounds.size + Vector2(240, 240)
	if street_view:
		extent = Vector2(610, 610)
	_scale = minf(size.x / extent.x, size.y / extent.y)
	_view.size = size / _scale
	_view.position = (car_at if street_view else bounds.get_center()) - _view.size * 0.5
	_occupied.clear()
	_draw_streets(city)
	_draw_legacy_roads()
	if not street_view:
		for site: Dictionary in city.district_entries():
			var anchor := _map3(site.position)
			_label(site.name, anchor, Color("#f4e4c5"), true)
	_draw_sites()
	_draw_car(car_at)
	_draw_scale()


func _draw_streets(city: Node3D) -> void:
	var explored: Dictionary = drive.progress.visited
	var first := Vector2i((_view.position / CoastRoute.GRID).floor())
	var last := Vector2i((_view.end / CoastRoute.GRID).floor())
	# Keep street vertices in metres. Godot applies one common transform to every batch.
	draw_set_transform(-_view.position * _scale, 0.0, Vector2.ONE * _scale)
	for x in range(first.x, last.x + 1):
		for z in range(first.y, last.y + 1):
			var cell := Vector2i(x, z)
			var known := explored.has(CoastRoute.cell_id(cell))
			var origin := Vector2(cell) * CoastRoute.GRID
			if known:
				draw_rect(Rect2(origin, Vector2.ONE * CoastRoute.GRID), Color("#304348"))
			var lines: PackedVector2Array = city.map_lines.get(cell, PackedVector2Array())
			if not lines.is_empty():
				var tint := STREET if known else Color("#435960")
				draw_multiline(lines, tint, (1.5 if street_view else 0.8) / _scale, false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_legacy_roads() -> void:
	var points: PackedVector3Array = drive.route.points
	var explored: Dictionary = drive.progress.visited
	for index in range(points.size() - 1):
		var a := Vector2(points[index].x, points[index].z)
		if _view.grow(8).has_point(a):
			var known := explored.has(CoastRoute.cell_id(CoastRoute.cell(points[index])))
			draw_line(_map(a), _map3(points[index + 1]),
				ROAD if known else Color("#81755f"), 2.0, true)
	var low := CoastRoute.LOOP_SOUTHWEST
	var high := CoastRoute.LOOP_NORTHEAST
	var loop := PackedVector2Array([low, Vector2(low.x, high.y), high, Vector2(high.x, low.y), low])
	for index in range(loop.size() - 1):
		draw_line(_map(loop[index]), _map(loop[index + 1]), ROAD, 1.6, true)
	for x: float in [-96, 96]:
		draw_line(_map(Vector2(x, 59)), _map(Vector2(x, -350)), STREET, 1.3, true)
	for z: float in [50, -48, -146, -244, -338]:
		draw_line(_map(Vector2(-96, z)), _map(Vector2(96, z)), STREET, 1.3, true)


func _draw_sites() -> void:
	for site: Dictionary in drive.route.sites:
		if not drive.progress.discovered.has(site.id):
			continue
		var pt := _map3(site.position)
		if not Rect2(Vector2.ZERO, size).has_point(pt):
			continue
		draw_circle(pt, 3.8, FOUND if site.garage else ACCENT)
		_label(site.name, pt, Color("#ede9df"), false)


func _label(value: String, at: Vector2, tint: Color, district: bool) -> void:
	var font := ThemeDB.fallback_font
	var font_size := 14 if district else 12
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var offset := Vector2(-width * 0.5, -14) if district else Vector2(8, -5)
	var x := clampf(at.x + offset.x, 3.0, maxf(3, size.x - width - 3))
	var box := Rect2(x, clampf(at.y + offset.y - font_size, 3, size.y - 20), width, font_size + 3)
	for previous in _occupied:
		if previous.intersects(box.grow(2.0)):
			return
	_occupied.append(box)
	var baseline := box.position + Vector2.DOWN * font_size
	draw_string_outline(font, baseline, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size,
		3, Color("#18262e"))
	draw_string(font, baseline, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tint)


func _draw_car(car_at: Vector2) -> void:
	var pt := _map(car_at)
	var facing: Vector3 = -drive.car.global_basis.z
	var heading := Vector2(facing.x, facing.z).normalized()
	var across := Vector2(-heading.y, heading.x)
	draw_circle(pt, 8.5, Color("#203336"))
	draw_colored_polygon(PackedVector2Array([pt + heading * 9, pt - heading * 5 + across * 5,
		pt - heading * 3, pt - heading * 5 - across * 5]), Color("#fff2d9"))


func _draw_scale() -> void:
	var metres := 100 if street_view else 1000
	var at := Vector2(12, size.y - 12)
	var end := at + Vector2.RIGHT * metres * _scale
	draw_line(at, end, STREET, 2.0)
	draw_line(at, at + Vector2.UP * 5, STREET, 1.0)
	draw_line(end, end + Vector2.UP * 5, STREET, 1.0)
	draw_string(ThemeDB.fallback_font, at + Vector2.UP * 7, "100 m" if street_view else "1 km",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, STREET)


func _map3(point: Vector3) -> Vector2:
	return _map(Vector2(point.x, point.z))


func _map(point: Vector2) -> Vector2:
	return (point - _view.position) * _scale
