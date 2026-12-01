extends Node3D

var _start: Transform3D
var _vibration_period := 0.0

@onready var car: RedlineCar = $Ignition
@onready var camera: Camera3D = $DriveCamera


func _ready() -> void:
	_start = car.global_transform


func _physics_process(delta: float) -> void:
	car.controls.read_controls()
	$TrackBuilder.brake_line.visible = car.braking_line_enabled
	if Input.is_action_just_pressed("camera"):
		camera.next_camera()
	if Input.is_action_just_pressed("reset_car") or car.position.y < -8.0:
		car.reset_at(_start)
		camera.snap()

	_vibration_period += delta
	if _vibration_period < 0.12:
		return
	_vibration_period = 0.0
	var intensity := 0.0
	for wheel in car.wheels:
		intensity = maxf(intensity, clampf(absf(wheel.slip_ratio) - 0.24, 0.0, 0.65))
	if intensity > 0.05 and absf(car.speed) > 3.0:
		for device in Input.get_connected_joypads():
			Input.start_joy_vibration(device, intensity * 0.70, intensity * 0.24, 0.13)
