extends Node3D

const INTERIOR_MASK := 1 << 18
const EXTERIOR_MASK := 1 << 19

const SCENERY := preload("res://world/coast/low_poly_scenery.gd")
const MODEL_ROOT := "res://assets/vehicles"
const PART_ROOT := "res://assets/parts"
const LOD_DISTANCES := Vector2(32.0, 66.0)
const CORNERS := ["FL", "FR", "RL", "RR"]
const TREAD_WIDTH := {"sport_white": 1.04, "slick_yellow": 1.07, "rally_orange": 1.03,
	"winter_blue": 0.93}

const WING_VARIANTS := {"club": "wing_club", "race": "wing_race"}
const LIP_VARIANTS := {"lip": "splitter_road", "race": "splitter_race"}

var _car: RedlineCar
var _preferences: Node
var _shell: Node3D
var _levels: Array[Node3D] = []
var _sockets: Array[Node3D] = []
var _bumper: Node3D
var _model_id := ""
var _lod := 0
var _mounted_parts: Dictionary[Node3D, String] = {}
var _steering_pivot: Node3D
var _alloy: StandardMaterial3D
var _tire_marks: StandardMaterial3D
var _paint: StandardMaterial3D
var _trim: StandardMaterial3D
var _rear_wing: Node3D
var _front_lip: Node3D
var _flares: Node3D
var _hubs: Array[Node3D] = []
var _spindles: Array[Node3D] = []
var _wheel_meshes: Array[Node3D] = []
var _rim_faces: Array[Node3D] = []
var _treads: Array[MeshInstance3D] = []
var _collision_hull: ConvexPolygonShape3D
var _collision_pose := Transform3D.IDENTITY
var _street_meshes: Dictionary[String, Mesh] = {}
var _street_body: MeshInstance3D
var _street_wheels: Array[MeshInstance3D] = []
var _custom_paint := false
var _high_meshes: Dictionary[String, Mesh] = {}
var _high_body: MeshInstance3D
var _high_hardware: Array[MeshInstance3D] = []


func _ready() -> void:
	_car = get_parent() as RedlineCar
	_preferences = get_node("/root/Preferences")
	_shell = Node3D.new()
	_shell.rotation.y = PI
	_shell.position.y = -0.72
	add_child(_shell)
	_build_cockpit()
	_build_parts()
	_alloy = _finish(Color("#939fac"), 0.76, 0.32)
	_tire_marks = _finish(Color("#30333a"), 0.10, 0.53)
	for corner in CORNERS:
		var hub := Node3D.new()
		hub.name = "Suspension_" + corner
		var spindle := Node3D.new()
		spindle.name = "Spindle"
		add_child(hub)
		hub.add_child(spindle)
		_hubs.append(hub)
		_spindles.append(spindle)
	_street_meshes = SCENERY.load_meshes(SCENERY.VEHICLES)
	_high_meshes = SCENERY.load_meshes(SCENERY.HIGH_VEHICLES)
	_load_model("ignition")
	_preferences.changed.connect(_apply_style)


func _process(_delta: float) -> void:
	_update_lod()
	for index in range(_car.wheels.size()):
		var wheel := _car.wheels[index]
		var hub := _hubs[index]
		hub.position = wheel.mount + Vector3.DOWN * (_car.ride_height - wheel.travel)
		hub.rotation.y = -wheel.steer_angle
		_spindles[index].rotation.x = -wheel.rolling_angle
	_steering_pivot.rotation.z = -_car.steer_angle * 4.0
	_front_lip.rotation.z = _car.damage * 0.15
	if _bumper != null:
		_bumper.rotation.z = _car.damage * 0.12


func apply_build(stats: Dictionary) -> void:
	var id: String = stats["car_id"]
	if id != _model_id:
		_load_model(id)
	var visuals: Dictionary = stats["appearance"]
	_custom_paint = visuals.has("Paint") or visuals.get("Body", "") == "carbon"
	_paint.albedo_color = Color(visuals.get("Paint", stats["paint"]))
	if visuals.get("Body", "") == "carbon":
		_paint.albedo_color = _paint.albedo_color.darkened(0.44)
	_flares.visible = visuals.get("Body", "") == "flares"
	_mount_part(_rear_wing, WING_VARIANTS.get(visuals.get("Rear Aero"), ""))
	_mount_part(_front_lip, LIP_VARIANTS.get(visuals.get("Front Aero"), ""))
	var rim_colors := {"bronze": "#aa7448", "silver": "#cad5de"}
	var tire_colors := {"sport_white": "#dce1db", "slick_yellow": "#e7ca55",
		"rally_orange": "#e78540", "winter_blue": "#75bad4"}
	var rim_choice: String = visuals.get("Wheels", "")
	_alloy.albedo_color = Color(rim_colors.get(rim_choice, "#939fac"))
	var rim_scale := 1.05 if rim_choice == "silver" else 1.0
	for detail in _rim_faces:
		detail.scale = Vector3(rim_scale, 1.0, rim_scale)
	var tread: String = visuals.get("Tires", "")
	_tire_marks.albedo_color = Color(tire_colors.get(tread, "#30333a"))
	for tire in _treads:
		var width_scale: float = TREAD_WIDTH.get(tread, 1.0)
		var shift := (width_scale - tire.scale.y) * tire.mesh.get_aabb().size.y * 0.5
		tire.scale.y = width_scale
		for part: Node3D in tire.get_parent().get_children():
			if part != tire:
				part.position.x += signf(part.position.x) * shift
	_apply_style()


func _build_parts() -> void:
	_paint = _finish(Color("#e5483c"), 0.42, 0.29)
	_paint.clearcoat_enabled = true
	_paint.clearcoat = 0.58
	_paint.vertex_color_use_as_albedo = true
	_trim = _finish(Color("#242934"), 0.35, 0.43)
	_rear_wing = Node3D.new()
	_rear_wing.name = "InstalledWing"
	add_child(_rear_wing)
	_rear_wing.hide()
	_front_lip = Node3D.new()
	_front_lip.name = "InstalledSplitter"
	add_child(_front_lip)
	_front_lip.hide()

	_flares = Node3D.new()
	add_child(_flares)
	for wheel in _car.wheels:
		var location := wheel.mount + Vector3(0.03 * signf(wheel.mount.x), 0.01, 0)
		_part_box(_flares, Vector3(0.33, 0.12, 0.62), location, _trim)
	_flares.hide()


func _load_model(id: String) -> void:
	if not _levels.is_empty():
		_rear_wing.reparent(self, false)
		_front_lip.reparent(self, false)
	for level in _levels:
		_remove_model(level)
	_levels.clear()
	for socket in _sockets:
		_remove_model(socket)
	_sockets.clear()
	_model_id = id
	_load_hardware(id)

	for index in range(3):
		var scene := load("%s/%s_lod%d.glb" % [MODEL_ROOT, id, index]) as PackedScene
		var model := scene.instantiate() as Node3D
		_shell.add_child(model)
		_levels.append(model)
		_style_panels(model, id)
		model.visible = index == 0

	var main_shell := _levels[0]
	_bumper = main_shell.find_child("car_" + id + "_bumper", true, false) as Node3D
	_attach_socket(_rear_wing, main_shell, "socket_rear_wing")
	_attach_socket(_front_lip, main_shell, "socket_front_splitter")
	_lod = 0
	_build_street_car(id)
	_build_high_car(id)
	_apply_style()


func _build_street_car(id: String) -> void:
	if _street_body != null:
		_remove_model(_street_body)
		_street_body = null
	for wheel in _street_wheels:
		_remove_model(wheel)
	_street_wheels.clear()
	if not _street_meshes.has(id):
		return
	_street_body = _mesh_piece(self, "LowPoly_" + id, _street_meshes[id])
	_street_body.position.y = -0.70
	_street_body.layers = EXTERIOR_MASK
	for index in range(CORNERS.size()):
		var key := "%s_wheel_%s" % [id, CORNERS[index]]
		if _street_meshes.has(key):
			_street_wheels.append(_mesh_piece(_spindles[index], "LowPoly_" + key, _street_meshes[key]))


func _build_high_car(id: String) -> void:
	if _high_body != null:
		_remove_model(_high_body)
		_high_body = null
	for piece in _high_hardware:
		_remove_model(piece)
	_high_hardware.clear()
	if not _high_meshes.has(id):
		return
	_high_body = _mesh_piece(self, "HighPoly_" + id, _high_meshes[id])
	_high_body.position.y = -0.70
	_high_body.layers = EXTERIOR_MASK
	for index in range(CORNERS.size()):
		var wheel := "%s_wheel_%s" % [id, CORNERS[index]]
		var brake := "%s_brake_%s" % [id, CORNERS[index]]
		if _high_meshes.has(wheel) and _high_meshes.has(brake):
			_high_hardware.append(_mesh_piece(_spindles[index], "HighPoly_" + wheel, _high_meshes[wheel]))
			_high_hardware.append(_mesh_piece(_hubs[index], "HighPoly_" + brake, _high_meshes[brake]))


func _mesh_piece(parent: Node3D, label: String, mesh: Mesh) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = label
	item.mesh = mesh
	parent.add_child(item)
	return item


func _apply_style() -> void:
	var use_street: bool = _street_body != null and _preferences.values.world_style == 1 \
		and not _custom_paint
	var use_high: bool = _high_body != null and _preferences.values.world_style == 2 and _lod == 0 \
		and not _custom_paint
	for index in range(_levels.size()):
		_levels[index].visible = index == _lod and not (use_street or use_high)
	if _street_body != null:
		_street_body.visible = use_street
	if _high_body != null:
		_high_body.visible = use_high
	for piece in _high_hardware:
		piece.visible = use_high and _high_hardware.size() == 2 * CORNERS.size()
	var alternate_wheels := _street_wheels.size() == CORNERS.size() and use_street
	var detailed_wheels := _high_hardware.size() == 2 * CORNERS.size() and use_high
	for index in range(_wheel_meshes.size()):
		_wheel_meshes[index].visible = not (alternate_wheels or detailed_wheels)
	for wheel in _street_wheels:
		wheel.visible = alternate_wheels


func _load_hardware(id: String) -> void:
	for mesh_root in _wheel_meshes:
		_remove_model(mesh_root)
	_wheel_meshes.clear()
	_rim_faces.clear()
	_treads.clear()

	var scene := load("%s/%s_hardware.glb" % [MODEL_ROOT, id]) as PackedScene
	var hardware := scene.instantiate() as Node3D
	_shell.add_child(hardware)
	var prefix := "car_" + id
	var hull := hardware.find_child(prefix + "_collision", true, false) as MeshInstance3D
	_collision_hull = hull.mesh.create_convex_shape()
	_collision_pose = global_transform.affine_inverse() * hull.global_transform

	for index in range(CORNERS.size()):
		var corner: String = CORNERS[index]
		_mount_hardware(hardware, prefix + "_wheel_" + corner, _spindles[index])
		_mount_hardware(hardware, prefix + "_brake_" + corner, _hubs[index])
	_remove_model(hardware)


func _mount_hardware(hardware: Node3D, element: String, mount: Node3D) -> void:
	var pivot := hardware.find_child(element, true, false) as Node3D
	pivot.reparent(mount, false)
	pivot.transform = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	_wheel_meshes.append(pivot)
	for child in pivot.get_children():
		var mesh := child as MeshInstance3D
		var mesh_name := String(mesh.name)
		if "_stripe_" in mesh_name:
			mesh.material_override = _tire_marks
		elif "_rim_" in mesh_name or "_spoke_" in mesh_name or "_hub_cap_" in mesh_name:
			mesh.material_override = _alloy
		if "_rim_" in mesh_name or "_inset_" in mesh_name:
			_rim_faces.append(mesh)
		if "_tire_" in mesh_name:
			_treads.append(mesh)


func fit_collision(chassis: CollisionShape3D) -> void:
	chassis.shape = _collision_hull
	chassis.transform = _collision_pose


func _attach_socket(part: Node3D, model: Node3D, socket_name: String) -> void:
	var socket := model.find_child(socket_name, true, false) as Node3D
	socket.reparent(_shell, true)
	_sockets.append(socket)
	part.reparent(socket, false)
	part.transform = Transform3D.IDENTITY


func _style_panels(model: Node3D, id: String) -> void:
	var prefix := "car_" + id
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var name_text := String(mesh.name)
		if name_text.begins_with(prefix + "_body") or name_text.begins_with(prefix + "_panel"):
			mesh.material_override = _paint
		if name_text.begins_with(prefix + "_cabin") or "_panel_roof" in name_text:
			mesh.layers = EXTERIOR_MASK


func _mount_part(mount: Node3D, id: String) -> void:
	mount.visible = not id.is_empty()
	if _mounted_parts.get(mount, "") == id:
		return
	_mounted_parts[mount] = id
	for child in mount.get_children():
		_remove_model(child)
	if not id.is_empty():
		var part := load("%s/%s.glb" % [PART_ROOT, id]) as PackedScene
		mount.add_child(part.instantiate())


func _remove_model(model: Node) -> void:
	model.get_parent().remove_child(model)
	model.queue_free()


func _update_lod() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var distance := global_position.distance_to(camera.global_position)
	var target := 0
	if distance >= LOD_DISTANCES.y:
		target = 2
	elif distance >= LOD_DISTANCES.x:
		target = 1
	if target != _lod:
		_lod = target
		_apply_style()


func _part_box(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> void:
	var shape := BoxMesh.new()
	shape.size = size
	var model := MeshInstance3D.new()
	model.mesh = shape
	model.material_override = material
	model.position = at
	parent.add_child(model)


func _build_cockpit() -> void:
	var dash := _finish(Color("#222731"), 0.0, 0.85)
	var trim := _finish(Color("#313740"), 0.15, 0.48)
	_cockpit_box(Vector3(1.32, 0.12, 0.29), Vector3(0, 0.12, -0.68), dash)
	_cockpit_box(Vector3(0.38, 0.12, 0.13), Vector3(-0.32, 0.20, -0.57), trim)
	_cockpit_box(Vector3(1.26, 0.055, 0.08), Vector3(0, 0.60, -0.39), trim)
	_cockpit_box(Vector3(1.26, 0.039, 1.01), Vector3(0, 0.625, 0.13), dash)
	for side in [-1.0, 1.0]:
		var pillar := _cockpit_box(
			Vector3(0.069, 0.49, 0.069), Vector3(side * 0.61, 0.36, -0.57), trim
		)
		pillar.rotation.x = 0.66

	_steering_pivot = Node3D.new()
	_steering_pivot.position = Vector3(-0.32, 0.19, -0.44)
	add_child(_steering_pivot)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.105
	rim.outer_radius = 0.128
	rim.rings = 24
	rim.ring_segments = 10
	var steering_wheel := MeshInstance3D.new()
	steering_wheel.mesh = rim
	steering_wheel.rotation.x = PI * 0.44
	steering_wheel.layers = INTERIOR_MASK
	steering_wheel.material_override = dash
	_steering_pivot.add_child(steering_wheel)
	var spoke := _cockpit_box(Vector3(0.2, 0.032, 0.031), Vector3.ZERO, trim)
	spoke.reparent(_steering_pivot, false)


func _cockpit_box(size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var model := BoxMesh.new()
	model.size = size
	var visual := MeshInstance3D.new()
	visual.mesh = model
	visual.position = at
	visual.layers = INTERIOR_MASK
	visual.material_override = material
	add_child(visual)
	return visual


func _finish(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material
