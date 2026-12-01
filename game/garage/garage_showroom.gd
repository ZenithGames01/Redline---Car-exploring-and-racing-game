extends SubViewportContainer

const CAR := preload("res://driving/ignition_car.tscn")

var _preview: RedlineCar
var _turntable: Node3D


func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	viewport.physics_object_picking = false
	viewport.msaa_3d = Viewport.MSAA_2X
	add_child(viewport)

	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#172231")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#c8d8f8")
	environment.ambient_light_energy = 0.82
	var world := WorldEnvironment.new()
	world.environment = environment
	viewport.add_child(world)
	_light(viewport, Vector3(-34.0, -28.0, 0), Color("#ffd9b8"), 1.65)
	_light(viewport, Vector3(-20.0, 149.0, 0), Color("#99cfff"), 1.08)

	var platform := CylinderMesh.new()
	platform.top_radius = 3.65
	platform.bottom_radius = 3.83
	platform.height = 0.18
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = platform
	floor_mesh.position.y = -0.15
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#2d394a")
	material.roughness = 0.75
	floor_mesh.material_override = material
	viewport.add_child(floor_mesh)

	_turntable = Node3D.new()
	_turntable.rotation.y = 0.58
	viewport.add_child(_turntable)
	_preview = CAR.instantiate()
	_preview.freeze = true
	_preview.position.y = 0.82
	_preview.collision_layer = 0
	_preview.collision_mask = 0
	_turntable.add_child(_preview)
	var camera := Camera3D.new()
	camera.position = Vector3(3.6, 2.12, 5.85)
	camera.fov = 34.0
	camera.set_cull_mask_value(19, false)
	viewport.add_child(camera)
	camera.look_at(Vector3(0, 0.55, 0))
	camera.make_current()


func show_build(stats: Dictionary) -> void:
	_preview.apply_build(stats)


func _process(delta: float) -> void:
	_turntable.rotate_y(delta * 0.26)


func _light(parent: Node, rotation_deg: Vector3, tint: Color, energy: float) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = rotation_deg
	light.light_color = tint
	light.light_energy = energy
	parent.add_child(light)
