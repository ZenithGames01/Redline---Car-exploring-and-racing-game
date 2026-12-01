extends Node3D

var rumble_enabled := true
var station := 0
var car_name := "Ignition"
var _vibration_period := 0.0
var _braking_line: Node3D
var _wheel := WheelFeedback.new()

@onready var car: RedlineCar = $Ignition
@onready var camera: Camera3D = $DriveCamera


func _ready() -> void:
	_braking_line = $TrackBuilder.brake_line
	if GarageState.ready_to_drive:
		car.apply_build(GarageState.stats())
		car_name = GarageState.catalog.cars[GarageState.selected_car]["name"]
		$Hud.update_car_name(car_name)
	print_verbose("REDLINE Test Track ready")


func select_station(index: int) -> void:
	station = clampi(index, 0, TrackStations.NAMES.size() - 1)
	_reset_car()


func _physics_process(delta: float) -> void:
	car.controls.read_controls()
	_braking_line.visible = car.braking_line_enabled
	if Input.is_action_just_pressed("third_person"):
		camera.set_mode(camera.THIRD_PERSON)
	elif Input.is_action_just_pressed("camera"):
		camera.next_camera()
	if Input.is_action_just_pressed("reset_car") or car.position.y < -8.0:
		_reset_car()

	_wheel.update(car, delta, get_window().has_focus())
	if not rumble_enabled:
		return
	_vibration_period += delta
	if _vibration_period >= 0.12:
		_vibration_period = 0.0
		_rumble()


func _reset_car() -> void:
	car.reset_at(TrackStations.start_pose(station))
	camera.snap()
	stop_feedback()


func stop_feedback() -> void:
	_wheel.stop()
	stop_rumble()


func stop_rumble() -> void:
	for device in Input.get_connected_joypads():
		Input.stop_joy_vibration(device)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_EXIT_TREE:
		stop_feedback()


func _rumble() -> void:
	if not get_window().has_focus() or absf(car.speed) < 3.0:
		return
	var intensity := 0.0
	for wheel in car.wheels:
		var slip := maxf(absf(wheel.slip_ratio), absf(wheel.slip_angle) * 2.0)
		intensity = maxf(intensity, clampf(slip - 0.24, 0.0, 0.55))
	if intensity <= 0.05:
		return
	for device in Input.get_connected_joypads():
		if _gamepad_is_driving(device):
			Input.start_joy_vibration(device, intensity * 0.58, intensity * 0.26, 0.12)


func _gamepad_is_driving(device: int) -> bool:
	return (
		Input.get_joy_axis(device, JOY_AXIS_TRIGGER_RIGHT) > 0.15
		or Input.get_joy_axis(device, JOY_AXIS_TRIGGER_LEFT) > 0.15
		or absf(Input.get_joy_axis(device, JOY_AXIS_LEFT_X)) > 0.15
		or Input.is_joy_button_pressed(device, JOY_BUTTON_B)
	)
