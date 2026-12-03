extends Control

signal closed

const EFFECT := preload("res://photo/photo_effect.gdshader")
const PATH := "user://photos"

var active := false
var last_photo := ""
var _session: DrivingSession
var _camera: Camera3D
var _effect := ShaderMaterial.new()
var _controls: PanelContainer
var _notice: Label
var _original_hour := 0.0
var _hour := 0.0
var _sky := 0
var _from_pause := false
var _anchor := Vector3.ZERO
var _taking_photo := false
var _sequence := 0
var _shoot: Button


func configure(session: DrivingSession) -> void:
	_session = session
	_camera = Camera3D.new()
	_camera.near = 0.07
	_camera.far = 3400.0
	_camera.set_cull_mask_value(19, false)
	_camera.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_camera)
	var plane := QuadMesh.new()
	plane.size = Vector2(2.0, 2.0)
	var lens := MeshInstance3D.new()
	lens.mesh = plane
	lens.position.z = -1.0
	lens.extra_cull_margin = 10.0
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_effect.shader = EFFECT
	_effect.render_priority = 126
	lens.material_override = _effect
	_camera.add_child(lens)
	_camera.hide()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_build_controls()
	hide()


func open(from_pause: bool) -> void:
	if active:
		return
	active = true
	_from_pause = from_pause
	_session.stop_feedback()
	_anchor = _session.car.global_position
	_camera.global_transform = _session.camera.global_transform
	_camera.fov = _session.camera.fov
	_camera.show()
	_camera.make_current()
	if _session.has_method("preview_photo"):
		_original_hour = _session.get("clock_hour")
		_hour = _original_hour
		_sky = 0
	_build_controls()
	get_tree().paused = true
	show()
	_shoot.grab_focus()


func _input(event: InputEvent) -> void:
	if not active or _taking_photo:
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("photo_mode"):
		get_viewport().set_input_as_handled()
		close()
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_look(event.relative.x * -0.004, event.relative.y * -0.004)


func _process(delta: float) -> void:
	if not active or _taking_photo:
		return
	var motion := Vector3(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	)
	var devices := Input.get_connected_joypads()
	if not devices.is_empty():
		var id := devices[0]
		var x := Input.get_joy_axis(id, JOY_AXIS_RIGHT_X)
		var y := Input.get_joy_axis(id, JOY_AXIS_RIGHT_Y)
		if Vector2(x, y).length() > 0.19:
			_look(-x * delta * 1.8, -y * delta * 1.8)
		if Input.is_joy_button_pressed(id, JOY_BUTTON_RIGHT_SHOULDER):
			motion.x += Input.get_joy_axis(id, JOY_AXIS_LEFT_X)
			motion.z += Input.get_joy_axis(id, JOY_AXIS_LEFT_Y)
			motion.y += Input.get_joy_axis(id, JOY_AXIS_TRIGGER_RIGHT)
			motion.y -= Input.get_joy_axis(id, JOY_AXIS_TRIGGER_LEFT)
	var step := _camera.global_basis * motion.limit_length() * delta * 8.0
	var offset := _camera.global_position + step - _anchor
	_camera.global_position = _anchor + offset.limit_length(35.0)
	_camera.global_position.y = maxf(_camera.global_position.y, _anchor.y - 0.5)


func _look(yaw: float, pitch: float) -> void:
	_camera.rotation.y += yaw
	_camera.rotation.x = clampf(_camera.rotation.x + pitch, -1.45, 1.45)
	_camera.rotation.z = 0.0


func close() -> void:
	if _taking_photo:
		return
	active = false
	_camera.hide()
	_session.camera.make_current()
	if _session.has_method("preview_photo"):
		_session.preview_photo(_original_hour, 0)
	get_tree().paused = _from_pause
	hide()
	closed.emit()


func capture() -> void:
	if _taking_photo:
		return
	_taking_photo = true
	_controls.hide()
	await RenderingServer.frame_post_draw
	var frame := get_viewport().get_texture().get_image()
	last_photo = ""
	if frame != null and not frame.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PATH))
		_sequence += 1
		var date := Time.get_datetime_string_from_system().replace(":", "-")
		var path := "%s/REDLINE-%s-%03d.png" % [PATH, date, _sequence]
		while FileAccess.file_exists(path):
			_sequence += 1
			path = "%s/REDLINE-%s-%03d.png" % [PATH, date, _sequence]
		if OS.has_feature("web"):
			JavaScriptBridge.download_buffer(frame.save_png_to_buffer(), path.get_file(), "image/png")
			last_photo = path
		elif frame.save_png(path) == OK:
			last_photo = path
	_controls.show()
	_taking_photo = false
	_notice.text = "Saved " + last_photo.get_file() if not last_photo.is_empty() \
		else "Photo could not save."
	_shoot.grab_focus()


func _build_controls() -> void:
	if _controls != null:
		remove_child(_controls)
		_controls.queue_free()
	_controls = PanelContainer.new()
	add_child(_controls)
	_controls.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	_controls.position += Vector2(22, -256)
	_controls.custom_minimum_size.x = 510
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color("#151f2ce8")
	skin.set_corner_radius_all(11)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		skin.set_content_margin(side, 13)
	_controls.add_theme_stylebox_override("panel", skin)
	var rows := VBoxContainer.new()
	_controls.add_child(rows)
	_label(rows, "Photo mode").add_theme_font_size_override("font_size", 23)
	_label(rows, "WASD move · Q/E rise · Right mouse look")
	_label(rows, "Right stick look · Hold RB/R1 to move with the left stick and triggers")
	var lens := HBoxContainer.new()
	rows.add_child(lens)
	_slider(lens, "Lens", 28.0, 85.0, _camera.fov, func(value: float) -> void: _camera.fov = value)
	_slider(lens, "Focus", 1.0, 40.0, 8.0, _set_effect.bind("focus"))
	_slider(lens, "Blur", 0.0, 1.0, 0.0, _set_effect.bind("aperture"))
	var sky := HBoxContainer.new()
	rows.add_child(sky)
	_options(sky, ["Natural", "Warm", "Cool", "Monochrome"], _set_effect_index)
	if _session.has_method("preview_photo"):
		_slider(sky, "Time", 0.0, 23.95, _hour, _set_time)
		_options(sky, ["Current sky", "Clear", "Rain", "Fog", "Snow"], _set_sky)
	var buttons := HBoxContainer.new()
	rows.add_child(buttons)
	var web := OS.has_feature("web")
	_shoot = _button(buttons, "Download PNG" if web else "Save PNG", capture)
	if not web:
		_button(buttons, "Open photo folder", _open_folder)
	_button(buttons, "Exit photo mode", close)
	_notice = _label(rows, "" if web else "Photos save to the REDLINE photo folder.")
	_effect.set_shader_parameter("aperture", 0.0)
	_effect.set_shader_parameter("focus", 8.0)
	_effect.set_shader_parameter("look_index", 0)


func _open_folder() -> void:
	var folder := ProjectSettings.globalize_path(PATH)
	DirAccess.make_dir_recursive_absolute(folder)
	OS.shell_open(folder)


func _set_effect(value: float, parameter: String) -> void:
	_effect.set_shader_parameter(parameter, value)


func _set_effect_index(index: int) -> void:
	_effect.set_shader_parameter("look_index", index)


func _set_time(value: float) -> void:
	_hour = value
	_session.preview_photo(_hour, _sky)


func _set_sky(value: int) -> void:
	_sky = value
	_session.preview_photo(_hour, _sky)


func _slider(parent: HBoxContainer, title: String, minimum: float, maximum: float,
		initial: float, update: Callable) -> void:
	_label(parent, title)
	var slider := HSlider.new()
	slider.custom_minimum_size = Vector2(83, 26)
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = 0.05
	slider.value = initial
	slider.value_changed.connect(update)
	parent.add_child(slider)


func _options(parent: HBoxContainer, entries: Array, update: Callable) -> void:
	var option := OptionButton.new()
	for entry: String in entries:
		option.add_item(entry)
	option.item_selected.connect(update)
	parent.add_child(option)


func _label(parent: Node, text: String) -> Label:
	var label := Label.new()
	label.text = text
	parent.add_child(label)
	return label


func _button(parent: Node, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 33
	button.pressed.connect(action)
	parent.add_child(button)
	return button
