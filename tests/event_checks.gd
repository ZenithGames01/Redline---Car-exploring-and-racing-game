extends SceneTree

var _coast: Node3D
var _race: Node3D
var _panel: Control
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var garage := root.get_node("GarageState")
	garage.selected_car = "rook"
	garage.install("Rear Aero", "wing_race")
	change_scene_to_file("res://world/coast/cinder_coast.tscn")
	await scene_changed
	_coast = current_scene
	_race = _coast.events
	_panel = _coast.get_node("Hud")._events
	_check("Events retain the current garage build", _coast.car_name == "Vela Rook"
		and _coast.car.get_node("Visual")._rear_wing.visible)
	await _check_countdown()
	await _check_race_rules()
	await _drive_event(0, 24.0)
	await _check_retry_button()
	await _drive_event(1, 17.2)
	_check_records()
	await _check_ghost()
	_panel.dismiss_result()
	await _wait_frames(8)
	_check("Returning to free roam restores traffic", not paused and _traffic_enabled(true))
	await _check_controller_menu()
	print("Coast event checks finished with %d failure(s)" % _failures)
	quit(int(_failures > 0))


func _check_countdown() -> void:
	_key(KEY_J, true)
	await _wait_frames(8)
	_key(KEY_J, false)
	_check("J opens the two-event menu", paused and _panel.menu_open)
	_panel._launch_buttons[0].pressed.emit()
	await _wait_frames(8)
	_check("Event starts the countdown and closes traffic", not paused and _traffic_enabled(false))
	var launch: Vector3 = _coast.car.position
	Input.action_press("accelerate")
	await _wait_frames(190)
	_check(
		"Throttle cannot get a head start during countdown",
		_coast.car.position.distance_to(launch) < 0.18 and _race.elapsed == 0.0
	)
	Input.action_release("accelerate")


func _check_race_rules() -> void:
	var course: CoastEvent = _race.current
	var center := course.route.points[course.gates[0]]
	var forward := course.route.forward_at(course.gates[0])
	var right := course.route.right_at(course.gates[0])
	_check("Gate counts a forward crossing through its width",
		course.crosses(0, center - forward * 10.0, center + forward * 10.0))
	_check("Gate ignores backward crossings and crossings outside the road",
		not course.crosses(0, center + forward, center - forward)
		and not course.crosses(0, center - forward + right * 8, center + forward + right * 8))

	var later := course.route.points[course.gates[1]]
	_check("Crossing a later gate cannot skip the current checkpoint",
		not course.crosses(0, later - forward * 2.0, later + forward * 2.0))
	while _race.stage == _race.Stage.COUNTDOWN:
		await physics_frame
	await _check_pause_clock()
	Input.action_press("reverse")
	await _wait_frames(350)
	Input.action_release("reverse")
	_check("Reversing away from the gate raises the wrong-way cue", _race.wrong_way)
	_key(KEY_T, true)
	await _wait_frames(5)
	_key(KEY_T, false)
	_check("Reset restarts the event at the start and clears checkpoint progress",
		_race.stage == _race.Stage.COUNTDOWN and _race.next_gate == 0
		and _coast.car.position.distance_to(course.start_pose.origin) < 0.2)


func _check_pause_clock() -> void:
	_key(KEY_ESCAPE, true)
	await _wait_frames(7)
	_key(KEY_ESCAPE, false)
	var before: float = _race.elapsed
	await _wait_frames(25)
	_check("Pausing an event freezes the race clock", paused and _race.elapsed == before)
	_key(KEY_ESCAPE, true)
	await _wait_frames(8)
	_key(KEY_ESCAPE, false)


func _drive_event(index: int, pace: float) -> void:
	if _race.stage == _race.Stage.FREE:
		_race.begin(index)
	while _race.stage == _race.Stage.COUNTDOWN:
		await physics_frame
	var course: CoastEvent = _race.current
	var point := course.start
	for step in range(120 * 112):
		point = _nearest_forward(course.route, point)
		var look := mini(point + 3, course.route.points.size() - 1)
		_point_at(course.route.points[look], pace)
		await physics_frame
		if _race.stage == _race.Stage.RESULT:
			break
	for action in ["accelerate", "brake", "steer_left", "steer_right"]:
		Input.action_release(action)
	await _wait_frames(8)
	_check("%s finished in %.3f s with all %d gates" % [course.title, _race.elapsed, _race.next_gate],
		_race.stage == _race.Stage.RESULT and _race.next_gate == course.gates.size()
		and paused and _panel._result.visible)
	if index == 0:
		_check("Sprint ran the pace rival", _race.rival != null and _race.rival.elapsed > 5.0)
	else:
		_check("Climb is timed without a pace rival", _race.rival == null)


func _nearest_forward(route: CoastRoute, index: int) -> int:
	var best := index
	var distance := _coast.car.position.distance_squared_to(route.points[index]) as float
	for next in range(index + 1, mini(route.points.size(), index + 14)):
		var candidate := _coast.car.position.distance_squared_to(route.points[next]) as float
		if candidate < distance:
			distance = candidate
			best = next
	return best


func _point_at(goal: Vector3, pace: float) -> void:
	var car: RedlineCar = _coast.car
	var forward := (-car.basis.z).slide(Vector3.UP).normalized()
	var direction := (goal - car.position).slide(Vector3.UP).normalized()
	var error := -forward.signed_angle_to(direction, Vector3.UP)
	Input.action_press("accelerate", clampf((pace - car.speed) * 0.25 + 0.23, 0.0, 1.0))
	Input.action_press("brake", clampf((car.speed - pace - 1.0) * 0.23, 0.0, 1.0))
	Input.action_press("steer_left", clampf(-error * 2.4, 0, 1))
	Input.action_press("steer_right", clampf(error * 2.4, 0, 1))


func _check_retry_button() -> void:
	if not _panel._result.visible:
		_race.leave()
		return
	_panel._retry.pressed.emit()
	await _wait_frames(8)
	_check("Retry returns to a fresh countdown without changing scenes",
		not paused and _race.stage == _race.Stage.COUNTDOWN and _race.next_gate == 0)
	_race.leave()


func _check_records() -> void:
	var profile := EventRecords.new()
	profile.load_from()
	_check(
		"Personal records persist for the selected car and both events",
		profile.best("harbor_sprint", "rook") > 0.0 and profile.best("switchback_climb", "rook") > 0.0
	)


func _check_ghost() -> void:
	var record := EventRecords.new()
	record.load_from()
	var samples := record.replay("switchback_climb", "rook")
	_check("A best hill climb stores its full ghost replay", samples.size() > 500)
	var best := record.best("switchback_climb", "rook")
	_check(
		"A slower run preserves the previous best and ghost",
		not record.register("switchback_climb", "rook", best + 1.0)
		and record.replay("switchback_climb", "rook").size() == samples.size()
	)
	_panel._retry.pressed.emit()
	await _wait_frames(8)
	_check("Retry creates the best ghost for the same car", _race.ghost != null)
	if _race.ghost != null:
		while _race.stage == _race.Stage.COUNTDOWN:
			await physics_frame
		await _wait_frames(50)
		var model := _race.ghost.get_child(0) as RedlineCar
		var position: Vector3 = _race.ghost.position
		await _wait_frames(200)
		_check(
			"Ghost moves along the saved run without car collisions",
			_race.ghost.position.distance_to(position) > 0.3 and model.collision_layer == 0
		)
	_race.leave()


func _check_controller_menu() -> void:
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_DPAD_UP
	button.pressed = true
	Input.parse_input_event(button)
	await _wait_frames(7)
	button.pressed = false
	Input.parse_input_event(button)
	_check(
		"Controller D-pad opens the event menu and focuses the first race",
		_panel.menu_open and _panel._launch_buttons[0].has_focus()
	)
	_panel.close_events()


func _traffic_enabled(expected: bool) -> bool:
	return _coast._traffic.all(func(driver: CoastTraffic) -> bool:
		return (driver.collision_layer == 4) == expected and driver.visible == expected)


func _key(code: int, pressed: bool) -> void:
	var input := InputEventKey.new()
	input.physical_keycode = code
	input.pressed = pressed
	Input.parse_input_event(input)


func _wait_frames(count: int) -> void:
	for frame in range(count):
		await physics_frame


func _check(description: String, result: bool) -> void:
	print(("%s " % ("PASS" if result else "FAIL")) + description)
	_failures += int(not result)
