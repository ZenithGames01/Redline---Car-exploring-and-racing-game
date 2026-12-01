extends SceneTree

var _failures := 0
var _settings: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_settings = root.get_node("Preferences")
	change_scene_to_file("res://scenes/foundation.tscn")
	await scene_changed
	var title := current_scene
	title.get_node("Card/Settings").pressed.emit()
	_check("Title settings expose the mixer, display, accessibility, and controls",
		title._settings.visible and title._settings._pages.get_tab_count() == 4)
	title._settings._focus.pressed.emit()
	_test_preferences()
	title.get_node("Card/Drive").pressed.emit()
	await scene_changed
	await _test_guide()
	change_scene_to_file("res://world/coast/cinder_coast.tscn")
	await scene_changed
	await _test_coast()
	_settings.reset()
	print("Phase 7 checks finished with %d failure(s)" % _failures)
	quit(int(_failures > 0))


func _test_preferences() -> void:
	_settings.change("Music", 0.0)
	_check("Music can be muted without muting the engine",
		AudioServer.is_bus_mute(AudioServer.get_bus_index("Music"))
		and not AudioServer.is_bus_mute(AudioServer.get_bus_index("Engine")))
	var overlap: String = _settings.set_key("handbrake", KEY_W)
	var remapped: String = _settings.set_key("handbrake", KEY_H)
	var events := InputMap.action_get_events("handbrake")
	_check("Remapping checks key conflicts and preserves the controller binding",
		not overlap.is_empty() and remapped.is_empty() and events.size() == 2
		and events.any(func(event: InputEvent) -> bool:
			return event is InputEventKey and event.physical_keycode == KEY_H))
	var stored := ConfigFile.new()
	_check("Mixer and key binding settings are stored together",
		stored.load("user://preferences.cfg") == OK
		and stored.get_value("settings", "Music") == 0.0
		and stored.get_value("bindings", "handbrake") == KEY_H)
	_settings.change("quality", 0)
	_check("Performance preset reduces 3D rendering scale",
		is_equal_approx(root.scaling_3d_scale, 0.7))
	_settings.reset()


func _test_guide() -> void:
	var track := current_scene
	var hud := track.get_node("Hud")
	_check("New drivers get the skippable Test Track tutorial", hud._guide.active)
	Input.action_press("accelerate")
	await _ticks(300)
	_check("Practice guide advances after the car reaches 30 km/h",
		hud._guide._step == 1 and track.car.speed > 8.33)
	Input.action_press("steer_right", 0.5)
	await _ticks(20)
	Input.action_release("steer_right")
	Input.action_release("accelerate")
	Input.action_press("brake")
	await _ticks(270)
	Input.action_release("brake")
	_check("Turning and stopping advance to the camera lesson", hud._guide._step == 3)
	_send_key(KEY_C, true)
	await _ticks(4)
	_send_key(KEY_C, false)
	_send_key(KEY_V, true)
	await _ticks(5)
	_send_key(KEY_V, false)
	_check("Camera practice restores the Third Person view", hud._guide._step == 5)
	hud._start_station()
	await _ticks(8)
	_check("Starting a station completes and saves the guide",
		_settings.values.tutorial_done and not hud._guide.active)
	hud._toggle_guide()
	_check("You can replay the driving guide", hud._guide.active and hud._guide._step == 0)
	hud._set_paused(true)
	_check("The pause menu offers a controller-focusable tutorial skip",
		hud._guide_pause.focus_mode == Control.FOCUS_ALL
		and hud._guide_pause.text == "Skip driving guide")
	hud._guide_pause.pressed.emit()
	_check("Skipping the guide returns to driving", not paused and not hud._guide.active)
	_settings.change("one_hand", true)
	_settings.set_key("accelerate", KEY_I)
	_send_key(KEY_SHIFT, true)
	await _ticks(12)
	_check("One-handed Shift shortcut reaches the handbrake", track.car.controls.handbrake == 1.0)
	_send_key(KEY_SHIFT, false)
	_send_key(KEY_UP, true)
	await _ticks(12)
	_check("One-handed arrow controls remain available after a keyboard remap",
		track.car.controls.throttle == 1.0)
	_send_key(KEY_UP, false)
	_settings.change("one_hand", false)


func _test_coast() -> void:
	var coast := current_scene
	var hud := coast.get_node("Hud")
	_settings.change("weather", 2)
	await _ticks(45)
	_check("Rain changes both road material and the actual tire surface",
		coast.car.wheels[0].surface == "wet_asphalt" and coast.sound.rain == 1.0
		and coast.land.kit.material(CoastRoads.ASPHALT).roughness < 0.3)
	coast.events.begin(0)
	await _ticks(6)
	_check("Closed events restore dry race conditions", coast.car.road_weather == "asphalt")
	coast.events.leave()
	_check("Returning to free roam restores the selected weather",
		coast.car.road_weather == "wet_asphalt")
	coast.events.begin_story({"course": "switchback_descent", "fog": true})
	var weather_age: float = coast.weather.age
	coast.weather.tick(205.0)
	coast.events.retry()
	_check("The fog mission keeps its conditions on retry without advancing free-roam weather",
		coast.weather.mode == coast.weather.Weather.FOG and coast.weather.age == weather_age)
	coast.events.leave()
	_settings.change("weather", 0)
	var summit: Vector3 = coast.route.points[coast.route.index_at_z(-1300.0)] + Vector3.UP * 0.83
	coast.car.reset_at(Transform3D(Basis.IDENTITY, summit))
	await _ticks(15)
	coast.weather.age = 541.0
	coast.weather.refresh()
	_check("Dynamic snow at altitude uses the snow surface", coast.car.road_weather == "snow")
	coast.weather.age = 0.0
	coast.weather.refresh()
	await _photo(hud, coast)
	_settings.change("palette", 2)
	_settings.change("minimal_hud", true)
	_settings.change("hud_scale", 1.2)
	_check("High contrast gates and a scaled minimal HUD update live",
		coast.events._active_color.albedo_color == Color("#fff16a")
		and not hud._readouts[0].visible and hud._readouts[1].visible
		and hud._readouts[1].scale.is_equal_approx(Vector2(1.2, 1.2)))
	await _audio(coast)


func _photo(hud: Node, coast: Node) -> void:
	var time: float = coast.clock_hour
	_send_key(KEY_P, true)
	await _ticks(8)
	_send_key(KEY_P, false)
	_check("Photo mode pauses the world, disables HUD and selects its camera",
		paused and not hud._root.visible and hud._photo._camera.current)
	hud._photo._set_time(20.8)
	hud._photo._set_sky(2)
	_check("Photo mode previews time and weather", is_equal_approx(coast.clock_hour, 20.8)
		and coast.car.road_weather == "wet_asphalt")
	hud._photo.close()
	await _ticks(8)
	_check("Exiting Photo mode restores the clock, weather, camera and HUD",
		not paused and coast.camera.current and hud._root.visible
		and absf(coast.clock_hour - time) < 0.1 and coast.car.road_weather == "asphalt")


func _audio(coast: Node) -> void:
	var mixer: Node = coast.sound
	var car: RedlineCar = coast.car
	var engine: AudioStreamPlayer = mixer._load
	var idle: float = engine.pitch_scale
	Input.action_press("accelerate")
	await _ticks(210)
	Input.action_release("accelerate")
	_check("Engine load layer follows revs and routes through the engine bus",
		engine.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD
		and engine.stream.loop_end == 22050 and engine.bus == "Engine" and engine.pitch_scale > idle
		and car.rpm > RedlineCar.RPM_IDLE)
	coast.events.begin(2)
	await _ticks(30)
	_check("A closed event brings in the original racing music layer",
		mixer.race_intensity == 1.0 and mixer._race_music.volume_db > -24.0)


func _send_key(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = down
	Input.parse_input_event(event)


func _ticks(count: int) -> void:
	for index in range(count):
		await physics_frame


func _check(description: String, check: bool) -> void:
	print(("%s " % ("PASS" if check else "FAIL")) + description)
	_failures += int(not check)
