extends SceneTree

const HZ := 120

var _track: Node3D
var _car: RedlineCar
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var track_scene := load("res://world/test_track.tscn") as PackedScene
	_track = track_scene.instantiate()
	root.add_child(_track)
	_car = _track.car
	await _practice_menu()
	await _station_contacts()
	await _surface_road()
	await _jump()
	await _banked_camera()
	await _check_manual_and_reverse()
	_check_wheel_signal()
	print("Test Track checks finished with %d failure(s)" % _failures)
	quit(int(_failures > 0))


func _practice_menu() -> void:
	_send_key(KEY_ESCAPE, true)
	await _ticks(5)
	_send_key(KEY_ESCAPE, false)
	var hud := _track.get_node("Hud")
	hud._station.select(1)
	# A base button's signal dispatch follows the same action as clicking it.
	var button: Button = hud._station.get_parent().get_node("StartStation")
	button.pressed.emit()
	await _ticks(40)
	var expected := TrackStations.start_pose(1).origin
	_check(
		"practice menu resumes at skidpad", not paused and _car.position.distance_to(expected) < 0.2
	)
	Input.action_press("accelerate")
	await _ticks(155)
	Input.action_release("accelerate")
	_send_key(KEY_T, true)
	await _ticks(5)
	_send_key(KEY_T, false)
	_check(
		"reset returns to selected station",
		_car.position.distance_to(expected) < 0.2 and absf(_car.speed) < 0.2
	)


func _station_contacts() -> void:
	for index in range(TrackStations.NAMES.size()):
		Input.action_press("brake")
		_track.select_station(index)
		await _ticks(90)
		_check(
			"%s has four loaded tires at start" % TrackStations.NAMES[index],
			_loaded_count() == 4 and _car.position.distance_to(TrackStations.LOCATIONS[index]) < 0.7
		)
		Input.action_release("brake")
	var camera := _track.get_node("DriveCamera") as Camera3D
	camera.set_mode(4)
	_check("cockpit camera renders interior without opaque glass",
		camera.get_cull_mask_value(19) and not camera.get_cull_mask_value(20))
	camera.set_mode(0)


func _surface_road() -> void:
	_track.select_station(5)
	await _ticks(35)
	var seen: Dictionary[String, bool] = {}
	var strongest := 0.0
	var on_ice := 0.0
	for tick in range(HZ * 38):
		var throttle := clampf((17.0 - _car.speed) * 0.14 + 0.23, 0.0, 1.0)
		Input.action_press("accelerate", throttle)
		await physics_frame
		for wheel in _car.wheels:
			if not wheel.touching or wheel.load <= 0.0:
				continue
			seen[wheel.surface] = true
			if wheel.surface == "ice":
				on_ice = maxf(on_ice, wheel.grip)
			elif wheel.surface == "concrete":
				strongest = maxf(strongest, wheel.grip)
		if seen.has("sand"):
			break
	Input.action_release("accelerate")
	_check("load measured on all ten surface types (%d)" % seen.size(), seen.size() == 10)
	_check(
		"ice grip %.2f, concrete grip %.2f" % [on_ice, strongest],
		on_ice > 0.0 and strongest > on_ice * 3.0
	)


func _jump() -> void:
	_track.select_station(4)
	await _ticks(35)
	var lifted := false
	var landed := false
	var max_height := 0.0
	var camera_frames := 0
	var centered_frames := 0
	Input.action_press("accelerate")
	for tick in range(HZ * 9):
		await physics_frame
		if _car.position.z < -124.0:
			max_height = maxf(max_height, _car.position.y)
			if _loaded_count() == 0 and _car.position.y > 1.9:
				lifted = true
				camera_frames += 1
				centered_frames += int(_camera_has_car())
			if lifted and _loaded_count() >= 3 and _car.position.z < -138.0:
				landed = true
				break
	Input.action_release("accelerate")
	_check("jump lifts all four tires and lands (%.2f m peak)" % max_height, lifted and landed)
	_check("jump leaves finite chassis state", _car.transform.is_finite())
	_check(
		"Third Person keeps the car and level horizon during the jump",
		camera_frames > 15 and float(centered_frames) / camera_frames >= 0.98
	)


func _camera_has_car() -> bool:
	var camera := _track.get_node("DriveCamera") as Camera3D
	return (
		camera.is_position_in_frustum(_car.position)
		and absf(camera.basis.x.dot(Vector3.UP)) < 0.015
		and (camera.position - _car.position).length() > 2.5
	)


func _banked_camera() -> void:
	_track.select_station(3)
	await _ticks(30)
	var radius := 34.5
	var on_bank := 0
	var framed := 0
	for step in range(HZ * 10):
		var inward := (TrackStations.BANK_CENTER - _car.position).slide(Vector3.UP)
		var offset := inward.length() - radius
		inward = inward.normalized()
		var heading := (inward.cross(Vector3.UP) + inward * clampf(offset / 5.5, -0.65, 0.65))
		var forward := (-_car.basis.z).slide(Vector3.UP).normalized()
		var error := -forward.signed_angle_to(heading.normalized(), Vector3.UP)
		var steering := clampf(0.19 + error * 2.5, -1.0, 1.0)
		_set_bank_inputs(steering)
		await physics_frame
		if step >= HZ * 2 and absf(offset) < 3.0 and absf(_car.basis.x.y) > 0.05:
			on_bank += 1
			framed += int(_camera_has_car())
	for action in ["accelerate", "steer_left", "steer_right"]:
		Input.action_release(action)
	_check(
		"Third Person stays level on the driving line of the banked turn (%d frames)" % on_bank,
		on_bank > 600 and float(framed) / on_bank >= 0.98
	)


func _set_bank_inputs(steering: float) -> void:
	Input.action_press("accelerate", clampf((12.0 - _car.speed) * 0.22 + 0.22, 0.0, 1.0))
	if steering >= 0.0:
		Input.action_release("steer_left")
		Input.action_press("steer_right", steering)
	else:
		Input.action_release("steer_right")
		Input.action_press("steer_left", -steering)


func _check_manual_and_reverse() -> void:
	_track.select_station(0)
	await _ticks(30)
	_car.gearbox = RedlineCar.Gearbox.MANUAL
	_send_key(KEY_E, true)
	await _ticks(3)
	_send_key(KEY_E, false)
	_check("manual rejects a shift with clutch engaged", _car.gear == 1)
	Input.action_press("clutch")
	Input.action_press("accelerate")
	await _ticks(72)
	_check(
		"clutch allows free revving with the car stopped",
		_car.rpm > 6100 and absf(_car.speed) < 0.1
	)
	_send_key(KEY_E, true)
	await _ticks(3)
	_send_key(KEY_E, false)
	_check("manual shifts while clutch is pressed", _car.gear == 2)
	Input.action_release("clutch")
	Input.action_release("accelerate")

	_car.gearbox = RedlineCar.Gearbox.AUTOMATIC
	_track.select_station(0)
	await _ticks(35)
	Input.action_press("reverse")
	await _ticks(180)
	_check("reverse engages and moves backward", _car.gear == -1 and _car.speed < -3.0)
	Input.action_release("reverse")
	Input.action_press("accelerate")
	await _ticks(300)
	Input.action_release("accelerate")
	_check("throttle brakes in reverse then drives forward", _car.gear > 0 and _car.speed > 3.0)


func _check_wheel_signal() -> void:
	_car.speed = 12.0
	for wheel in _car.wheels.slice(0, 2):
		wheel.touching = true
		wheel.load = 3250.0
		wheel.grip = 1.0
		wheel.slip_angle = 0.11
	var right := WheelFeedback.force_sample(_car)
	for wheel in _car.wheels.slice(0, 2):
		wheel.slip_angle = -0.11
	var left := WheelFeedback.force_sample(_car)
	_check(
		"wheel alignment reverses with front tire slip", right > 0.0 and is_equal_approx(right, -left)
	)
	_car.speed = 0.0
	_check("wheel alignment is off at rest", is_zero_approx(WheelFeedback.force_sample(_car)))


func _loaded_count() -> int:
	var count := 0
	for wheel in _car.wheels:
		count += int(wheel.touching and wheel.load > 0.0)
	return count


func _send_key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)


func _ticks(count: int) -> void:
	for tick in range(count):
		await physics_frame


func _check(label: String, passed: bool) -> void:
	print(("%s " % ("PASS" if passed else "FAIL")) + label)
	_failures += int(not passed)
