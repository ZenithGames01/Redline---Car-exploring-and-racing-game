extends Node3D

const ASPHALT := Color("#343842")
const SHOULDER := Color("#656266")
const LINE := Color("#f6d69c")
const RED := Color("#d84e42")
const CONCRETE := Color("#777883")
const GRASS := Color("#585748")
const SCENERY := preload("res://world/coast/low_poly_scenery.gd")

var brake_line: Node3D
var scenery := SCENERY.new()

var _materials: Dictionary[Color, StandardMaterial3D] = {}


func _ready() -> void:
	_ground("grass", Vector3(4400, 2, 4400), Vector3(0, -1.21, -920), GRASS)
	_ground("asphalt", Vector3(25, 0.34, 2500), Vector3(0, -0.17, -1110), ASPHALT)
	_ground("concrete", Vector3(132, 0.32, 142), Vector3(77, -0.16, -39), CONCRETE)
	_ground("asphalt", Vector3(130, 0.34, 24), Vector3(69, -0.17, -137), ASPHALT)
	_runway_marks()
	_braking_line()
	_handling_pad()
	_surface_lanes()
	_banked_turn()
	_facility()
	_horizon()
	_scenery()
	Preferences.changed.connect(_apply_style)
	_apply_style()


func _scenery() -> void:
	scenery.load_pack()
	for index in range(4):
		var at := Vector3(-21.5, -0.21, 7.0 - 9.1 * index)
		scenery.place(self, "fence", at, Vector3(6.8, 1.2, 0.22), PI * 0.5)
	for index in range(6):
		var at := Vector3(150.0 + float(index % 2) * 7.0, -0.21, 26.0 - 24.0 * index)
		scenery.place(self, "tree", at, Vector3(4.0, 6.0, 4.0), index * 1.8)


func _apply_style() -> void:
	var low_poly: bool = Preferences.values.world_style == 1
	scenery.set_enabled(low_poly)
	_material(ASPHALT).albedo_color = Color("#48546a") if low_poly else ASPHALT
	_material(GRASS).albedo_color = Color("#577857") if low_poly else GRASS


func _runway_marks() -> void:
	for edge in [-11.8, 11.8]:
		_mark(Vector3(0.16, 0.024, 2480), Vector3(edge, 0.014, -1110), LINE)
	for distance in range(0, 2340, 24):
		_mark(Vector3(0.19, 0.026, 8), Vector3(0, 0.015, -distance), Color("#d5d3cb"))
	for distance in range(100, 2301, 100):
		_mark(Vector3(2.0, 0.04, 0.22), Vector3(-10.7, 0.02, -distance), LINE)
		if distance % 200 == 0:
			_sign("%d M" % distance, Vector3(-15, 0, -distance), SHOULDER)
	for edge in [-9.0, 9.0]:
		_mark(Vector3(3.2, 0.05, 0.85), Vector3(edge, 0.025, 11.0), RED)
	for index in range(16):
		var color := Color("#dedbd3") if index % 2 == 0 else ASPHALT
		_mark(Vector3(1.4, 0.024, 0.64), Vector3(index * 1.4 - 10.5, 0.014, 0.0), color)


func _braking_line() -> void:
	brake_line = Node3D.new()
	add_child(brake_line)
	for index in range(24):
		var color := Color("#f9c36a").lerp(RED, index / 23.0)
		var dash := _box(Vector3(0.7, 0.026, 2.9), color)
		dash.position = Vector3(0, 0.017, -2180.0 - index * 6.0)
		dash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		brake_line.add_child(dash)


func _handling_pad() -> void:
	var center := Vector3(79, 0, -48)
	for index in range(96):
		var angle := TAU * index / 96.0
		var radial := Vector3(cos(angle), 0, sin(angle))
		for radius in [21.0, 26.0, 31.0]:
			var mark := _mark(Vector3(0.14, 0.026, 1.35), center + radial * radius, LINE)
			mark.position.y = 0.013
			mark.rotation.y = -angle
	for index in range(8):
		var cone_x := 119.0 + (3.0 if index % 2 == 0 else -3.0)
		_cone(Vector3(cone_x, 0.0, -84.0 + index * 12.0))
	_sign("02  /  SKIDPAD & SLALOM", Vector3(61, 0, 29), Color("#313946"))
	_sign("01  /  ACCELERATION & BRAKES", Vector3(-20, 0, 16), RED)
	for index in range(5):
		_mark(Vector3(0.6, 0.032, 4.4), Vector3(31 + index * 4.0, 0.016, 6), LINE)


func _surface_lanes() -> void:
	var shades := [
		Color("#30404c"), Color("#8c8984"), Color("#9b886e"), Color("#815849"),
		Color("#5a483d"), Color("#bccad7"), Color("#83a7b8"), Color("#5c634c"), Color("#a38b60"),
	]
	var surfaces := [
		"wet_asphalt", "concrete", "gravel", "dirt", "mud", "snow", "ice", "grass", "sand",
	]
	for index in range(surfaces.size()):
		var distance := -175.0 - index * 36.0
		var key: String = surfaces[index]
		_ground(key, Vector3(25, 0.31, 36), Vector3(76, -0.17, distance), shades[index])
		_sign(key.replace("_", " ").to_upper(), Vector3(93, 0, distance + 12), shades[index])
	_ground("asphalt", Vector3(26, 0.34, 30), Vector3(76, -0.17, -145), ASPHALT)
	_ground("concrete", Vector3(12, 0.34, 98), Vector3(103, -0.14, -165), CONCRETE)
	var jump := _ground("concrete", Vector3(6.8, 0.38, 9.0), Vector3(103, 0.93, -128), RED)
	jump.rotation.x = deg_to_rad(13.0)
	_sign("03  /  SURFACE ROAD  →", Vector3(76, 0, -121), Color("#374956"))
	_sign("JUMP", Vector3(110, 0, -121), RED)


func _banked_turn() -> void:
	var center := TrackStations.BANK_CENTER
	_ground("asphalt", Vector3(34, 0.34, 18), Vector3(-14, -0.17, -93), ASPHALT)
	var points := PackedVector3Array()
	const STEPS := 40
	for index in range(STEPS):
		var start := TAU * index / STEPS
		var end := TAU * (index + 1) / STEPS
		var inner_a := _bank_point(center, start, TrackStations.BANK_INNER, -0.08)
		var inner_b := _bank_point(center, end, TrackStations.BANK_INNER, -0.08)
		var outer_a := _bank_point(center, start, TrackStations.BANK_OUTER, 2.6)
		var outer_b := _bank_point(center, end, TrackStations.BANK_OUTER, 2.6)
		points.append_array(PackedVector3Array([
			inner_a, outer_a, outer_b, inner_a, outer_b, inner_b,
		]))
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _material(ASPHALT))
	for vertex in points:
		mesh.surface_set_normal(Vector3.UP)
		mesh.surface_add_vertex(vertex)
	mesh.surface_end()
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	add_child(visual)
	var body := StaticBody3D.new()
	body.set_meta(&"surface", "asphalt")
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(points)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	add_child(body)
	var entry := _ground("asphalt", Vector3(9, 0.35, 29), Vector3(-33, 0.50, -108), ASPHALT)
	entry.rotation.x = deg_to_rad(3.1)
	_sign("04  /  BANKED TURN", Vector3(-31, 0, -116), Color("#313946"))


func _bank_point(center: Vector3, angle: float, radius: float, height: float) -> Vector3:
	return center + Vector3(cos(angle) * radius, height, sin(angle) * radius)


func _facility() -> void:
	_mark(Vector3(4.0, 5, 4.0), Vector3(-6.0, 2.5, 16), Color("#292e39"))
	_mark(Vector3(4.0, 5, 4.0), Vector3(6.0, 2.5, 16), Color("#292e39"))
	_mark(Vector3(16.1, 2.1, 4.0), Vector3(0, 5.8, 16), Color("#1b2230"))
	_mark(Vector3(16.2, 0.18, 4.1), Vector3(0, 6.78, 16), RED)
	_label("R E D L I N E   /   T E S T   T R A C K", Vector3(0, 5.8, 18.05), 0.014)
	for index in range(4):
		var location := Vector3(26 + index * 9.0, 2.9, 26)
		_mark(Vector3(8.8, 5.8, 13), location, Color("#404b53"))
		_mark(Vector3(8.9, 0.26, 13.08), location + Vector3(0, 2.92, 0), RED)
		_mark(Vector3(6.1, 3.65, 0.08), location + Vector3(0, -1.0, -6.55), Color("#252e3b"))
	for index in range(11):
		var location := Vector3(-19, 0, -index * 48.0)
		_mark(Vector3(0.22, 7, 0.22), location + Vector3.UP * 3.5, Color("#2e3340"))
		_mark(Vector3(2.1, 0.18, 0.53), location + Vector3(0.95, 7.0, 0), LINE)


func _horizon() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 1267
	for index in range(28):
		var angle := TAU * index / 28.0
		var rock := CylinderMesh.new()
		rock.top_radius = random.randf_range(8, 70)
		rock.bottom_radius = random.randf_range(205, 390)
		rock.height = random.randf_range(100, 300)
		rock.radial_segments = 5
		rock.rings = 1
		var mesh := MeshInstance3D.new()
		mesh.mesh = rock
		mesh.position = Vector3(cos(angle) * 1910, rock.height * 0.32 - 10, sin(angle) * 2010 - 570)
		mesh.rotation.y = angle + 1.4
		mesh.material_override = _material(Color("#4c4956").lightened(random.randf_range(0.0, 0.24)))
		add_child(mesh)


func _ground(surface: String, size: Vector3, at: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.set_meta(&"surface", surface)
	body.position = at
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	add_child(body)
	body.add_child(_box(size, color))
	return body


func _mark(size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var result := _box(size, color)
	result.position = at
	if size.y < 0.06:
		result.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(result)
	return result


func _box(size: Vector3, color: Color) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	var visual := MeshInstance3D.new()
	visual.mesh = box
	visual.material_override = _material(color)
	return visual


func _material(color: Color) -> StandardMaterial3D:
	if _materials.has(color):
		return _materials[color]
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.87
	_materials[color] = material
	return material


func _cone(at: Vector3) -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.047
	cone.bottom_radius = 0.31
	cone.height = 0.67
	cone.radial_segments = 12
	var marker := MeshInstance3D.new()
	marker.mesh = cone
	marker.material_override = _material(RED)
	marker.position = at + Vector3.UP * 0.34
	add_child(marker)


func _sign(text: String, at: Vector3, color: Color) -> void:
	_mark(Vector3(0.22, 2.0, 0.22), at + Vector3.UP, SHOULDER)
	_mark(Vector3(5.8, 0.85, 0.16), at + Vector3.UP * 2.02, color)
	_label(text, at + Vector3(0, 2.02, 0.084), 0.006)


func _label(text: String, at: Vector3, pixel_size: float) -> void:
	var label := Label3D.new()
	label.text = text
	label.pixel_size = pixel_size
	label.font_size = 46
	label.modulate = Color("#fff2dc")
	label.position = at
	add_child(label)
