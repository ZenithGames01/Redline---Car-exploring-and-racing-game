extends Camera3D

const CAMERA_NAMES := ["Chase", "Close chase", "Hood", "Bumper", "Cockpit"]

@export var car: RedlineCar

var mode := 0
var _snapped := false


func next_camera() -> void:
	mode = (mode + 1) % CAMERA_NAMES.size()
	_snapped = false


func snap() -> void:
	_snapped = false


func _process(delta: float) -> void:
	var pose := car.get_global_transform_interpolated()
	var target := pose.origin
	var forward := -pose.basis.z
	var camera_position: Vector3
	if mode < 2:
		var distance := 6.4 if mode == 0 else 4.4
		var height := 2.3 if mode == 0 else 1.7
		camera_position = target - forward * distance + Vector3.UP * height
		var cast := PhysicsRayQueryParameters3D.create(target + Vector3.UP, camera_position, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(cast)
		if not hit.is_empty():
			camera_position = hit.position + hit.normal * 0.45
		target += forward * 3.8 + Vector3.UP * 0.28
	else:
		var offsets := [Vector3(0, 0.43, -0.96), Vector3(0, -0.11, -2.22), Vector3(-0.33, 0.55, 0.02)]
		camera_position = pose * offsets[mode - 2]
		target = camera_position + forward * 18.0 + pose.basis.y * 0.12

	var blend := 1.0 - exp(-9.0 * delta) if _snapped and mode < 2 else 1.0
	global_position = global_position.lerp(camera_position, blend)
	look_at(target, Vector3.UP if mode < 2 else pose.basis.y)
	fov = lerpf(fov, 68.0 + clampf(absf(car.speed) / 4.2, 0.0, 13.0), blend)
	_snapped = true
