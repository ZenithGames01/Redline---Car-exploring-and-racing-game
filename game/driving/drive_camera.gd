extends Camera3D

const THIRD_PERSON := 0
const COCKPIT_VIEW := 4
const EXTERIOR_LAYER := 20
const INTERIOR_LAYER := 19

const CAMERA_NAMES := ["Third Person", "Third Person Close", "Hood", "Bumper", "Cockpit"]

@export var car: RedlineCar

var mode := 0
var _snapped := false
var _road_heading := Vector3.FORWARD


func _ready() -> void:
	# The car pose already arrives interpolated; the camera moves in render frames.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	set_mode(THIRD_PERSON)


func set_mode(index: int) -> void:
	mode = posmod(index, CAMERA_NAMES.size())
	set_cull_mask_value(EXTERIOR_LAYER, mode != COCKPIT_VIEW)
	set_cull_mask_value(INTERIOR_LAYER, mode == COCKPIT_VIEW)
	car.get_node("Visual").set_cockpit_view(mode == COCKPIT_VIEW)
	snap()


func next_camera() -> void:
	set_mode(mode + 1)


func snap() -> void:
	_snapped = false


func _process(delta: float) -> void:
	var pose := car.get_global_transform_interpolated()
	if mode <= 1:
		_follow_exterior(pose, delta)
	else:
		_follow_mounted(pose)
	_snapped = true


func _follow_exterior(pose: Transform3D, delta: float) -> void:
	var flat_forward := (-pose.basis.z).slide(Vector3.UP)
	var blend := 1.0 - exp(-10.0 * delta) if _snapped else 1.0
	if flat_forward.length_squared() > 0.08:
		var turn := _road_heading.signed_angle_to(flat_forward.normalized(), Vector3.UP)
		_road_heading = _road_heading.rotated(Vector3.UP, turn * blend)

	var close := mode == 1
	var distance := 3.95 if close else 5.3
	var height := 1.65 if close else 2.48
	var desired := pose.origin - _road_heading * distance + Vector3.UP * height
	var position_before_collision := global_position.lerp(desired, blend)
	var pivot := pose.origin + Vector3.UP * 0.75
	var cast := PhysicsRayQueryParameters3D.create(pivot, position_before_collision, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(cast)
	if not hit.is_empty():
		position_before_collision = hit.position + hit.normal * 0.30
	global_position = position_before_collision

	var look_ahead := lerpf(2.1, 3.1, smoothstep(0.0, 40.0, absf(car.speed)))
	look_at(pose.origin + _road_heading * look_ahead + Vector3.UP * 0.16)
	var zoom := 0.0 if Preferences.values.steady_camera else clampf(absf(car.speed) / 6.3, 0.0, 10.0)
	fov = lerpf(fov, 65.0 + zoom, blend)


func _follow_mounted(pose: Transform3D) -> void:
	var offsets := [Vector3(0, 0.43, -0.96), Vector3(0, -0.11, -2.22), Vector3(-0.30, 0.48, 0.08)]
	global_position = pose * offsets[mode - 2]
	var up := Vector3.UP if Preferences.values.steady_camera else pose.basis.y
	var target := global_position - pose.basis.z * 18.0 + up * 0.12
	look_at(target, up)
	fov = 68.0
