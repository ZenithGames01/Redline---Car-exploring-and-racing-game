extends CenterContainer

signal closed

var _pages: TabContainer
var _focus: Button
var _capture: String
var _status: Label
var _key_buttons: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()


func open() -> void:
	_rebuild()
	show()
	_pages.get_tab_bar().grab_focus()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if _capture != "" and event is InputEventKey and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		if event.physical_keycode != KEY_ESCAPE:
			var error := Preferences.set_key(_capture, event.physical_keycode)
			_status.text = "Binding saved." if error.is_empty() else error
		else:
			_status.text = "Binding canceled."
		_key_buttons[_capture].text = _key_text(_capture)
		_capture = ""
	elif event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_close()


func _rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_key_buttons.clear()
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 646
	var shade := StyleBoxFlat.new()
	shade.bg_color = Color("#151f2c")
	shade.set_corner_radius_all(12)
	for side in [SIDE_TOP, SIDE_BOTTOM, SIDE_LEFT, SIDE_RIGHT]:
		shade.set_content_margin(side, 22)
	panel.add_theme_stylebox_override("panel", shade)
	add_child(panel)
	var body := VBoxContainer.new()
	panel.add_child(body)
	var title := _label(body, "Settings")
	title.add_theme_font_size_override("font_size", 27)
	_pages = TabContainer.new()
	_pages.custom_minimum_size.y = 392
	body.add_child(_pages)
	_audio(_page("Audio"))
	_display(_page("Display"))
	_access(_page("Accessibility"))
	_controls(_page("Controls"))
	_status = _label(body, "Changes save automatically.")
	var footer := HBoxContainer.new()
	body.add_child(footer)
	_focus = _button(footer, "Back", _close)
	_focus.size_flags_horizontal = SIZE_EXPAND_FILL
	_button(footer, "Restore defaults", _reset)


func _page(title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_pages.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 9)
	scroll.add_child(list)
	return list


func _audio(page: VBoxContainer) -> void:
	for label: String in Preferences.BUS_LABELS:
		_slider(page, label, label, 0.0, 1.0, 0.05)


func _display(page: VBoxContainer) -> void:
	_option(page, "World style", "world_style", Preferences.WORLD_STYLES)
	_option(page, "Graphics quality", "quality", Preferences.QUALITY)
	_option(page, "Free-roam weather", "weather", Preferences.WEATHER)
	_toggle(page, "Performance overlay", "show_performance")


func _access(page: VBoxContainer) -> void:
	_slider(page, "Driving HUD scale", "hud_scale", 0.8, 1.25, 0.05)
	_toggle(page, "Minimal driving HUD", "minimal_hud")
	_option(page, "Checkpoint colors", "palette", Preferences.PALETTES)
	_option(page, "Subtitle size", "subtitle_size", ["Small", "Medium", "Large"])
	_toggle(page, "Dark subtitle background", "subtitle_backdrop")
	_toggle(page, "Reduce camera motion and speed zoom", "steady_camera")


func _controls(page: VBoxContainer) -> void:
	_toggle(page, "One-handed keys · Shift + Down reverses · Shift handbrake", "one_hand")
	for action: String in Preferences.BINDINGS:
		var line := _row(page, Preferences.BINDINGS[action])
		_key_buttons[action] = _button(line, _key_text(action), _listen.bind(action))
		_key_buttons[action].custom_minimum_size.x = 120


func _listen(action: String) -> void:
	if not _capture.is_empty():
		_key_buttons[_capture].text = _key_text(_capture)
	_capture = action
	_key_buttons[action].text = "Press a key"
	_status.text = "Press Esc to cancel."


func _key_text(action: String) -> String:
	var names := PackedStringArray()
	for input in InputMap.action_get_events(action):
		if input is InputEventKey:
			names.append(OS.get_keycode_string(input.physical_keycode))
	return " / ".join(names)


func _slider(page: VBoxContainer, title: String, key: String, low: float, high: float,
		step: float) -> void:
	var line := _row(page, title)
	var slider := HSlider.new()
	slider.custom_minimum_size = Vector2(240, 29)
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.value = Preferences.values[key]
	var value := _label(line, "%d%%" % roundi(slider.value * 100))
	value.custom_minimum_size.x = 48
	line.add_child(slider)
	slider.value_changed.connect(func(amount: float) -> void:
		value.text = "%d%%" % roundi(amount * 100)
		Preferences.change(key, amount))


func _option(page: VBoxContainer, text: String, key: String, entries: Array) -> void:
	var line := _row(page, text)
	var select := OptionButton.new()
	select.custom_minimum_size = Vector2(180, 32)
	for entry: String in entries:
		select.add_item(entry)
	select.select(Preferences.values[key])
	select.item_selected.connect(func(index: int) -> void: Preferences.change(key, index))
	line.add_child(select)


func _toggle(page: VBoxContainer, text: String, key: String) -> void:
	var toggle := CheckButton.new()
	toggle.text = text
	toggle.button_pressed = Preferences.values[key]
	toggle.toggled.connect(func(enabled: bool) -> void: Preferences.change(key, enabled))
	page.add_child(toggle)


func _row(page: VBoxContainer, title: String) -> HBoxContainer:
	var line := HBoxContainer.new()
	page.add_child(line)
	_label(line, title).size_flags_horizontal = SIZE_EXPAND_FILL
	return line


func _label(parent: Node, title: String) -> Label:
	var label := Label.new()
	label.text = title
	parent.add_child(label)
	return label


func _button(parent: Node, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 33
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _reset() -> void:
	Preferences.reset()
	open()


func _close() -> void:
	_capture = ""
	hide()
	closed.emit()
