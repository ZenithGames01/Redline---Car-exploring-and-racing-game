extends Node3D

const INTERIOR_MASK := 1 << 18
const EXTERIOR_MASK := 1 << 19

const SHELL := preload("res://assets/ignition_prototype.glb")

var _car: RedlineCar
var _shell: Node3D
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
	_shell = SHELL.instantiate() as Node3D
	_shell.rotation.y = PI
	_shell.position.y = -0.72
	add_child(_shell)
	for part_name in ["car_ignition_cabin", "car_ignition_roof"]:
		var part := _shell.get_node(part_name) as MeshInstance3D
		part.layers = EXTERIOR_MASK
	_build_cockpit()
	_build_parts()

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
	for index in range(_car.wheels.size()):
		var wheel := _car.wheels[index]
		var hub := _hubs[index]
		hub.position = wheel.mount + Vector3.DOWN * (_car.ride_height - wheel.travel)
		hub.rotation.y = -wheel.steer_angle
		_rims[index].rotation.x = -wheel.rolling_angle
	_steering_pivot.rotation.z = -_car.steer_angle * 4.0
	var bumper := _shell.get_node_or_null("car_ignition_splitter") as Node3D
	if bumper != null:
		bumper.rotation.z = _car.damage * 0.19


func apply_build(stats: Dictionary) -> void:
	var visuals: Dictionary = stats["appearance"]
	_paint.albedo_color = Color(visuals.get("Paint", stats["paint"]))
	if visuals.get("Body", "") == "carbon":
		_paint.albedo_color = _paint.albedo_color.darkened(0.44)
	_flares.visible = visuals.get("Body", "") == "flares"
	_rear_wing.visible = visuals.has("Rear Aero")
	_rear_wing.scale = Vector3(1, 1.38, 1) if visuals.get("Rear Aero") == "race" else Vector3.ONE
	_front_lip.visible = visuals.has("Front Aero")
	_front_lip.scale.z = 1.65 if visuals.get("Front Aero") == "race" else 1.0
	var rim_colors := {"bronze": "#aa7448", "silver": "#cad5de"}
	var tire_colors := {"sport_white": "#dce1db", "slick_yellow": "#e7ca55",
		"rally_orange": "#e78540", "winter_blue": "#75bad4"}
	_alloy.albedo_color = Color(rim_colors.get(visuals.get("Wheels"), "#939fac"))
	_tire_marks.albedo_color = Color(tire_colors.get(visuals.get("Tires"), "#30333a"))


func _build_parts() -> void:
	_paint = _finish(Color("#e5483c"), 0.42, 0.29)
	_paint.clearcoat_enabled = true
	_paint.clearcoat = 0.58
	for part_name in ["car_ignition_body", "car_ignition_roof"]:
		var panel := _shell.get_node(part_name) as MeshInstance3D
		panel.material_override = _paint

	_trim = _finish(Color("#242934"), 0.35, 0.43)
	_rear_wing = Node3D.new()
	_rear_wing.position = Vector3(0, 0.14, 1.81)
	add_child(_rear_wing)
	_part_box(_rear_wing, Vector3(1.69, 0.085, 0.30), Vector3(0, 0.34, 0.05), _trim)
	for side in [-1.0, 1.0]:
		_part_box(_rear_wing, Vector3(0.075, 0.34, 0.12), Vector3(side * 0.53, 0.17, 0), _trim)
	_rear_wing.hide()

	_front_lip = Node3D.new()
	_front_lip.position = Vector3(0, -0.28, -2.12)
	add_child(_front_lip)
	_part_box(_front_lip, Vector3(1.78, 0.068, 0.24), Vector3.ZERO, _trim)
	_front_lip.hide()

	_flares = Node3D.new()
	add_child(_flares)
	for wheel in _car.wheels:
		var location := wheel.mount + Vector3(0.03 * signf(wheel.mount.x), 0.01, 0)
		_part_box(_flares, Vector3(0.33, 0.12, 0.62), location, _trim)
	_flares.hide()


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
