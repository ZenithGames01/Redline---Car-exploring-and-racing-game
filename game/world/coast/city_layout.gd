extends Node3D

const BUILDINGS := preload("res://world/coast/city_architecture.gd")
const STREETS := preload("res://world/coast/city_streets.gd")
const TERRAIN := preload("res://world/coast/city_terrain.gd")
const VEGETATION := preload("res://world/coast/city_vegetation.gd")
const ORIGINAL := preload("res://world/coast/city_fallback.gd")
const SOURCES := ["north_beach", "harbor", "ridge"]
const NAMES := ["North Beach Quarter", "Port Meridian", "Lantern Ridge"]
const GARAGES := ["quarter_garage", "meridian_garage", "lantern_garage"]
const CENTERS := [Vector2(0, 1500), Vector2(2720, 1500), Vector2(2720, 4220)]
const HALF := 1300.0
const SPAWNS := [Vector2(-7.1, 15.0), Vector2(-0.5, -161.0), Vector2(-2.1, -365.8)]
const HEADINGS := [Vector2(0.159, 0.987), Vector2(-1.0, 0.0), Vector2(1.0, -0.029)]

var supplied := true
var connectors: Array[PackedVector3Array] = []
var district_spawns: Array[Transform3D] = []
var building_counts := PackedInt32Array()
var map_lines: Dictionary[Vector2i, PackedVector2Array] = {}
var architecture := BUILDINGS.new()
var streets := STREETS.new()
var _grounds: Array = []
var _entries: Array[Dictionary] = []
var _wet := false
var _snow := false
var _night := false


func build(land: Node3D, route: CoastRoute) -> void:
	name = "CityDistricts"
	land.add_child(self)
	for id: String in SOURCES:
		supplied = supplied and FileAccess.file_exists(_path(id))
	for i in SOURCES.size():
		var data: Dictionary
		if supplied:
			data = JSON.parse_string(FileAccess.get_file_as_string(_path(SOURCES[i])))
		else:
			data = ORIGINAL.tile(i)
		var ground := TERRAIN.new()
		var turn := -1.0 if i == 0 else 1.0
		ground.build(self, data, CENTERS[i], turn, i)
		_grounds.append(ground)
		VEGETATION.new().build(self, data, ground, i)
		streets.add_tile(data, ground.street_point)
		_register_buildings(i, data, ground)
		_register_roads(data, ground)
		_register_garage(i, ground, route, land.kit)
	_build_passages(land.kit)
	architecture.finish(self)
	streets.finish(self)


func _path(id: String) -> String:
	return "res://assets/map_supplied/%s.json" % id


func _register_buildings(i: int, data: Dictionary, ground: RefCounted) -> void:
	var start := architecture.building_count
	for row: Array in data.buildings:
		var corners := PackedVector2Array()
		var lowest := INF
		var highest := -INF
		for offset in range(0, row[0].size(), 2):
			var local := Vector2(row[0][offset], row[0][offset + 1])
			var at: Vector2 = ground.to_world_xz(local)
			var y: float = ground.height_local(local)
			corners.append(at)
			lowest = minf(y, lowest)
			highest = maxf(y, highest)
		if corners.is_empty():
			continue
		# Put the plinth into the sloping terrain; keep the roof above its highest corner.
		var plinth := lowest - 0.35
		architecture.add_building(corners, plinth, float(row[2]) + highest - plinth,
			i, architecture.building_count)
	building_counts.append(architecture.building_count - start)


func _register_roads(data: Dictionary, ground: RefCounted) -> void:
	for line: Array in data.roads:
		for k in range(2, line.size(), 2):
			var p: Vector2 = ground.to_world_xz(Vector2(line[k - 2], line[k - 1]))
			var q: Vector2 = ground.to_world_xz(Vector2(line[k], line[k + 1]))
			_map_segment(p, q)


func _map_segment(a: Vector2, b: Vector2) -> void:
	var pieces := maxi(1, ceili(a.distance_to(b) / 50.0))
	for i in pieces:
		var p := a.lerp(b, i / float(pieces))
		var q := a.lerp(b, (i + 1) / float(pieces))
		var middle := (p + q) * 0.5
		var cell := CoastRoute.cell(Vector3(middle.x, 0, middle.y))
		if not map_lines.has(cell):
			map_lines[cell] = PackedVector2Array()
		map_lines[cell].append(p)
		map_lines[cell].append(q)


func _register_garage(i: int, ground: RefCounted, route: CoastRoute, kit: CoastKit) -> void:
	var local: Vector2 = SPAWNS[i] if supplied else Vector2(0, 65)
	var dir: Vector2 = HEADINGS[i] if supplied else Vector2(0, 1)
	dir *= ground.turn
	var road: Vector3 = ground.street_point(Vector3(local.x, 0, local.y))
	var basis := Basis.looking_at(Vector3(dir.x, 0, dir.y).normalized())
	var pose := Transform3D(basis, road + Vector3.UP * 0.85)
	district_spawns.append(pose)
	var entry := {"id": GARAGES[i], "name": NAMES[i], "garage": true, "pose": pose,
		"position": road}
	_entries.append(entry)
	var site := entry.duplicate()
	site.name = "%s Garage" % NAMES[i]
	route.sites.append(site)
	var near := road + basis.x * (6.6 if supplied else 8.2) - basis.z * 12.0
	near.y = terrain_height(Vector2(near.x, near.z))
	var beacon := Node3D.new()
	beacon.position = near
	beacon.basis = basis
	add_child(beacon)
	kit.sign(beacon, "GARAGE  /  " + str(NAMES[i]).to_upper(), Vector3.ZERO, 5.5, Color("#216166"))


func _build_passages(kit: CoastKit) -> void:
	var quay := Vector2(-10.0, 1296.3) if supplied else Vector2(0, 1300)
	var west := Vector2(-1296.5, -428.5) if supplied else Vector2(-1300, 0)
	var port_west := Vector2(-1291, 433) if supplied else Vector2(-1300, 0)
	var south := Vector2(275.0, 1297.0) if supplied else Vector2(260, 1300)
	var ridge := Vector2(353.3, -1298.0) if supplied else Vector2(260, -1300)
	_passage(Vector3(0, 0.035, 57.5), _on_road(0, quay), kit, "NORTH BEACH")
	_passage(_on_road(0, west), _on_road(1, port_west), kit, "PORT MERIDIAN")
	_passage(_on_road(1, south), _on_road(2, ridge), kit, "LANTERN RIDGE")


func _on_road(tile: int, p: Vector2) -> Vector3:
	return _grounds[tile].street_point(Vector3(p.x, 0, p.y))


func _passage(a: Vector3, b: Vector3, kit: CoastKit, title: String) -> void:
	var line := PackedVector3Array()
	var count := ceili(a.distance_to(b) / 8.0)
	for j in range(count + 1):
		var t := float(j) / count
		var p := a.lerp(b, t)
		p.y += 2.2 * sin(t * PI) * sin(t * PI)
		line.append(p)
		if j % 5 == 2 and t > 0.12 and t < 0.88:
			var depth := maxf(3.0, p.y + 5.0)
			kit.block(self, Vector3(3.5, depth, 2.4), p - Vector3.UP * (0.2 + depth / 2),
				Color("#626c6e"))
	connectors.append(line)
	streets.add_connector(line, 11.5, true)
	_map_segment(Vector2(a.x, a.z), Vector2(b.x, b.z))
	var right := (b - a).normalized().cross(Vector3.UP)
	var tag := Node3D.new()
	tag.position = line[ceili(count * 0.28)] + right * 6.3
	tag.basis = Basis.looking_at((b - a).slide(Vector3.UP).normalized())
	add_child(tag)
	kit.sign(tag, title, Vector3.ZERO, 7.0, Color("#286351"))


func map_bounds() -> Rect2:
	return Rect2(-1390, -3745, 5500, 9380)


func district_entries() -> Array[Dictionary]:
	return _entries


func district_at(at: Vector3) -> String:
	var p := Vector2(at.x, at.z)
	for i in CENTERS.size():
		var offset := (p - Vector2(CENTERS[i])).abs()
		if maxf(offset.x, offset.y) <= HALF:
			return NAMES[i]
	return ""


func terrain_height(point: Vector2) -> float:
	for ground: RefCounted in _grounds:
		var local: Vector2 = ground.to_local_xz(point)
		if maxf(absf(local.x), absf(local.y)) <= HALF:
			return ground.height_local(local)
	return 0.0


func stream_at(at: Vector3) -> void:
	architecture.stream_at(at)
	streets.stream_at(at)


func set_weather(wet: bool, snow: bool) -> void:
	_wet = wet
	_snow = snow
	_update_materials()


func set_night(enabled: bool) -> void:
	if _night != enabled:
		_night = enabled
		architecture.set_night(enabled)
		_update_materials()


func apply_style() -> void:
	architecture.set_high_detail(Preferences.values.world_style == 2)
	_update_materials()


func _update_materials() -> void:
	streets.set_conditions(Preferences.values.world_style == 2, _wet, _snow, _night)
