extends SceneTree

var _failures := 0


func _initialize() -> void:
	_verify.call_deferred()


func _verify() -> void:
	var project_scene := str(ProjectSettings.get_setting("application/run/main_scene"))
	if change_scene_to_file(project_scene) != OK:
		_check("main scene loaded", false)
		quit(1)
		return
	await scene_changed

	var drive := current_scene.get_node_or_null("Card/Drive") as Button
	var quit_button := current_scene.get_node_or_null("Card/Quit") as Button
	var explore := current_scene.get_node_or_null("Card/Explore") as Button
	_check("title opens with Explore Cinder Coast focused", explore != null and explore.has_focus())
	_check("Quit action connected", quit_button != null and quit_button.pressed.has_connections())
	if drive == null or not drive.pressed.has_connections():
		quit(1)
		return
	drive.pressed.emit()
	await scene_changed
	var track := current_scene
	var car := track.get_node_or_null("Ignition") as RedlineCar
	if car == null:
		_check("Test Track instantiated the coupe", false)
		quit(1)
		return

	await _ticks(30)
	_send_key(KEY_W, true)
	await _ticks(180)
	_send_key(KEY_W, false)
	_check("physical W moves the coupe forward", car.speed > 4.0 and car.position.z < 5.0)
	await _check_camera_and_reset(track, car)
	await _check_gamepad_and_pause(track, car)
	print("Startup and input checks finished with %d failure(s)" % _failures)
	quit(int(_failures > 0))


func _check_camera_and_reset(track: Node, car: RedlineCar) -> void:
	var drive_camera: Camera3D = track.get_node("DriveCamera")
	var relative := car.to_local(drive_camera.global_position)
	_check(
		"drive starts with the Third Person camera above and behind",
		drive_camera.mode == 0 and relative.z > 4.0 and relative.y > 1.5
	)
	_send_key(KEY_C, true)
	await _ticks(2)
	_send_key(KEY_C, false)
	_check("physical C cycles the camera", drive_camera.mode == 1)
	drive_camera.set_mode(4)
	_send_key(KEY_V, true)
	await _ticks(3)
	_send_key(KEY_V, false)
	_check("physical V restores Third Person from the cockpit", drive_camera.mode == 0)
	_send_key(KEY_F2, true)
	await _ticks(4)
	_send_key(KEY_F2, false)
	_check("physical F2 reveals diagnostic overlay", track.get_node("Hud")._debug.visible)
	_send_key(KEY_T, true)
	await _ticks(6)
	_send_key(KEY_T, false)
	_check(
		"physical T resets the car on the grid",
		car.position.distance_to(Vector3(0, 0.83, 8)) < 0.2 and absf(car.speed) < 0.2
	)


func _check_gamepad_and_pause(track: Node, car: RedlineCar) -> void:
	var rt := InputEventJoypadMotion.new()
	rt.axis = JOY_AXIS_TRIGGER_RIGHT
	rt.axis_value = 0.6
	Input.parse_input_event(rt)
	await _ticks(144)
	rt.axis_value = 0.0
	Input.parse_input_event(rt)
	_check("analog trigger reaches throttle", car.speed > 1.0)

	_send_key(KEY_ESCAPE, true)
	await _ticks(4)
	_send_key(KEY_ESCAPE, false)
	var hud := track.get_node("Hud")
	_check("Escape pauses and focuses Resume", paused and hud._resume.has_focus())
	hud._resume.pressed.emit()
	await _ticks(4)
	_check("Resume unpauses the Test Track", not paused)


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
