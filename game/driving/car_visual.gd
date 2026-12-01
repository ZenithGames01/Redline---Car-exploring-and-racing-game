extends Node3D

const INTERIOR_MASK := 1 << 18
const EXTERIOR_MASK := 1 << 19

const SHELL := preload("res://assets/ignition_prototype.glb")

var _car: RedlineCar
var _shell: Node3D
var _steering_pivot: Node3D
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

	var rubber := _finish(Color("#171821"), 0.0, 0.89)
	var alloy := _finish(Color("#939fac"), 0.76, 0.32)
	var disc := _finish(Color("#343b48"), 0.65, 0.42)
	for wheel in _car.wheels:
		var hub := Node3D.new()
		var rim := Node3D.new()
		add_child(hub)
		hub.add_child(rim)
		_hubs.append(hub)
		_rims.append(rim)
		_cylinder(rim, _car.tire_radius, 0.27, 28, rubber)
		_cylinder(rim, 0.222, 0.274, 24, alloy)
		_cylinder(rim, 0.169, 0.280, 20, disc)
		_cylinder(rim, 0.055, 0.29, 12, alloy)
		for index in range(5):
			var arm := Node3D.new()
			arm.rotation.x = index * TAU / 5.0
			rim.add_child(arm)
			var mesh := BoxMesh.new()
			mesh.size = Vector3(0.284, 0.15, 0.030)
			var spoke := MeshInstance3D.new()
			spoke.mesh = mesh
			spoke.material_override = alloy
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
