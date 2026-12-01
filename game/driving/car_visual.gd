extends Node3D

const INTERIOR_MASK := 1 << 18
const EXTERIOR_MASK := 1 << 19

const MODEL_ROOT := "res://assets/vehicles"
const PART_ROOT := "res://assets/parts"
const LOD_DISTANCES := Vector2(32.0, 66.0)

const WING_VARIANTS := {"club": "wing_club", "race": "wing_race"}
const LIP_VARIANTS := {"lip": "splitter_road", "race": "splitter_race"}

var _car: RedlineCar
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
var _rims: Array[Node3D] = []


func _ready() -> void:
	_car = get_parent() as RedlineCar
	_shell = Node3D.new()
	_shell.rotation.y = PI
	_shell.position.y = -0.72
	add_child(_shell)
	_build_cockpit()
	_build_parts()
	_load_model("ignition")

	var rubber := _finish(Color("#171821"), 0.0, 0.89)
	_alloy = _finish(Color("#939fac"), 0.76, 0.32)
	_tire_marks = _finish(Color("#30333a"), 0.10, 0.53)
	var disc := _finish(Color("#343b48"), 0.65, 0.42)
	for wheel in _car.wheels:
		var hub := Node3D.new()
		var rim := Node3D.new()
		add_child(hub)
		hub.add_child(rim)
		_hubs.append(hub)
		_rims.append(rim)
		_cylinder(rim, _car.tire_radius, 0.27, 28, rubber)
		_cylinder(rim, 0.238, 0.272, 24, _tire_marks)
		_cylinder(rim, 0.222, 0.274, 24, _alloy)
		_cylinder(rim, 0.169, 0.280, 20, disc)
		_cylinder(rim, 0.055, 0.29, 12, _alloy)
		for index in range(5):
			var arm := Node3D.new()
			arm.rotation.x = index * TAU / 5.0
			rim.add_child(arm)
			var mesh := BoxMesh.new()
			mesh.size = Vector3(0.284, 0.15, 0.030)
			var spoke := MeshInstance3D.new()
			spoke.mesh = mesh
			spoke.material_override = _alloy
			spoke.position.y = 0.118
			arm.add_child(spoke)


func _process(_delta: float) -> void:
	_update_lod()
	for index in range(_car.wheels.size()):
		var wheel := _car.wheels[index]
		var hub := _hubs[index]
		hub.position = wheel.mount + Vector3.DOWN * (_car.ride_height - wheel.travel)
		hub.rotation.y = -wheel.steer_angle
		_rims[index].rotation.x = -wheel.rolling_angle
	_steering_pivot.rotation.z = -_car.steer_angle * 4.0
	_front_lip.rotation.z = _car.damage * 0.15
	if _bumper != null:
		_bumper.rotation.z = _car.damage * 0.12


func apply_build(stats: Dictionary) -> void:
	var id: String = stats["car_id"]
	if id != _model_id:
		_load_model(id)
	var visuals: Dictionary = stats["appearance"]
	_paint.albedo_color = Color(visuals.get("Paint", stats["paint"]))
	if visuals.get("Body", "") == "carbon":
		_paint.albedo_color = _paint.albedo_color.darkened(0.44)
	_flares.visible = visuals.get("Body", "") == "flares"
	_mount_part(_rear_wing, WING_VARIANTS.get(visuals.get("Rear Aero"), ""))
	_mount_part(_front_lip, LIP_VARIANTS.get(visuals.get("Front Aero"), ""))
	var rim_colors := {"bronze": "#aa7448", "silver": "#cad5de"}
	var tire_colors := {"sport_white": "#dce1db", "slick_yellow": "#e7ca55",
		"rally_orange": "#e78540", "winter_blue": "#75bad4"}
	_alloy.albedo_color = Color(rim_colors.get(visuals.get("Wheels"), "#939fac"))
	_tire_marks.albedo_color = Color(tire_colors.get(visuals.get("Tires"), "#30333a"))


func _build_parts() -> void:
	_paint = _finish(Color("#e5483c"), 0.42, 0.29)
	_paint.clearcoat_enabled = true
	_paint.clearcoat = 0.58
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
		_levels[_lod].hide()
		_levels[target].show()
		_lod = target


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


func _cylinder(
	parent: Node3D, radius: float, width: float, sides: int, material: Material
) -> void:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = width
	cylinder.radial_segments = sides
	cylinder.rings = 1
	var mesh := MeshInstance3D.new()
	mesh.mesh = cylinder
	mesh.material_override = material
	mesh.rotation.z = PI * 0.5
	parent.add_child(mesh)
