class_name CoastTraffic
extends AnimatableBody3D

const CORNERS := [
	Vector3(-93.2, 0.0, 50), Vector3(96.2, 0.0, 50), Vector3(96.2, 0.0, -244),
	Vector3(-93.2, 0.0, -244),
]

var speed := 0.0
var pace := 8.0
var progress := 0.0
var route: Curve3D
var _standard: Node3D


func configure(kit: CoastKit, tint: Color, offset: float, preferred_speed: float) -> void:
	route = Curve3D.new()
	route.bake_interval = 1.5
	for index in range(CORNERS.size()):
		var at: Vector3 = CORNERS[index]
		var inbound := (at - Vector3(CORNERS[posmod(index - 1, CORNERS.size())])).normalized()
		var outbound := (Vector3(CORNERS[(index + 1) % CORNERS.size()]) - at).normalized()
		route.add_point(at - inbound * 6.0, -inbound * 3.0, inbound * 3.0)
		route.add_point(at + outbound * 6.0, -outbound * 3.0, outbound * 3.0)
	route.add_point(route.get_point_position(0), route.get_point_in(0))
	progress = offset
	pace = preferred_speed
	speed = pace
	collision_layer = 4
	collision_mask = 0
	sync_to_physics = false
	var body := BoxShape3D.new()
	body.size = Vector3(1.75, 1.1, 3.8)
	var collision := CollisionShape3D.new()
	collision.position.y = 0.60
	collision.shape = body
	add_child(collision)
	_standard = Node3D.new()
	add_child(_standard)
	kit.block(_standard, Vector3(1.75, 0.57, 3.84), Vector3(0, 0.52, 0), tint)
	kit.block(_standard, Vector3(1.39, 0.59, 2.02), Vector3(0, 1.05, 0.19), Color("#293743"))
	for side in [-1, 1]:
		for axle in [-1, 1]:
			var wheel := CylinderMesh.new()
			wheel.top_radius = 0.31
			wheel.bottom_radius = 0.31
			wheel.height = 0.22
			wheel.radial_segments = 12
			var model := MeshInstance3D.new()
			model.mesh = wheel
			model.material_override = kit.material(Color("#222733"))
			model.position = Vector3(side * 0.80, 0.31, axle * 1.23)
			model.rotation.z = PI * 0.5
			_standard.add_child(model)
		kit.block(_standard, Vector3(0.34, 0.12, 0.03),
			Vector3(side * 0.56, 0.56, 1.92), Color("#ff5d4e"))
	_move()


func _physics_process(delta: float) -> void:
	var forward := -global_basis.z
	var origin := global_position + Vector3.UP * 0.65
	var nose := origin + forward * 1.8
	var ray := PhysicsRayQueryParameters3D.create(nose, nose + forward * 12.0, 6, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	var target := pace
	if not hit.is_empty():
		target = minf(pace, maxf(0.0, nose.distance_to(hit.position) - 3.0) * 0.85)
	speed = move_toward(speed, target, delta * (6.0 if target < speed else 1.6))
	progress = fposmod(progress + speed * delta, route.get_baked_length())
	_move()


func _move() -> void:
	var front := fposmod(progress + 0.8, route.get_baked_length())
	var point := route.sample_baked(progress)
	var direction := (route.sample_baked(front) - point).normalized()
	transform = Transform3D(Basis.looking_at(direction), point + Vector3.UP * 0.032)
