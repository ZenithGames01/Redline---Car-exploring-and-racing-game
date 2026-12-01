extends Node3D

const SHELL := preload("res://assets/ignition_prototype.glb")

var _car: RedlineCar
var _shell: Node3D
var _hubs: Array[Node3D] = []
var _rims: Array[Node3D] = []


func _ready() -> void:
	_car = get_parent() as RedlineCar
	_shell = SHELL.instantiate() as Node3D
	_shell.rotation.y = PI
	_shell.position.y = -0.72
	add_child(_shell)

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
	var bumper := _shell.get_node_or_null("car_ignition_splitter") as Node3D
	if bumper != null:
		bumper.rotation.z = _car.damage * 0.19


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
