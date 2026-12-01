class_name DriveInput
extends RefCounted

var throttle := 0.0
var brake := 0.0
var handbrake := 0.0
var steer := 0.0
var reverse := false
var shift := 0
var clutch := 0.0


func read_controls() -> void:
	throttle = Input.get_action_strength("accelerate")
	brake = Input.get_action_strength("brake")
	handbrake = Input.get_action_strength("handbrake")
	steer = Input.get_axis("steer_left", "steer_right")
	reverse = Input.is_action_pressed("reverse")
	clutch = Input.get_action_strength("clutch")
	shift = int(Input.is_action_just_pressed("shift_up"))
	shift -= int(Input.is_action_just_pressed("shift_down"))
