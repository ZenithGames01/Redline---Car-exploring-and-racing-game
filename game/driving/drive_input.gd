class_name DriveInput
extends RefCounted

var throttle := 0.0
var brake := 0.0
var handbrake := 0.0
var steer := 0.0
var reverse := false
var shift := 0
var clutch := 0.0


func read_controls(one_handed := false) -> void:
	throttle = Input.get_action_strength("accelerate")
	brake = Input.get_action_strength("brake")
	handbrake = Input.get_action_strength("handbrake")
	steer = Input.get_axis("steer_left", "steer_right")
	reverse = Input.is_action_pressed("reverse")
	clutch = Input.get_action_strength("clutch")
	shift = int(Input.is_action_just_pressed("shift_up"))
	shift -= int(Input.is_action_just_pressed("shift_down"))
	if one_handed:
		throttle = maxf(throttle, float(Input.is_physical_key_pressed(KEY_UP)))
		brake = maxf(brake, float(Input.is_physical_key_pressed(KEY_DOWN)))
		var left := float(Input.is_physical_key_pressed(KEY_LEFT))
		var right := float(Input.is_physical_key_pressed(KEY_RIGHT))
		if left != right:
			steer = right - left
		var shift_held := Input.is_physical_key_pressed(KEY_SHIFT)
		if shift_held and Input.is_physical_key_pressed(KEY_DOWN):
			reverse = true
			brake = 0.0
		elif shift_held:
			handbrake = 1.0
