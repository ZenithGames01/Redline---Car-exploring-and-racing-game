extends CenterContainer

signal closed

const MAP := preload("res://world/coast/coast_map.gd")

var drive: Node3D
var _board: Control
var _buttons: Array[Button] = []
var _scale_button: Button
var _resume: Button
var _count: Label


func setup(session: Node3D) -> void:
	drive = session
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(842, 606)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#141e2a")
	style.set_corner_radius_all(12)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		style.set_content_margin(side, 20)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 18)
	panel.add_child(columns)

	var map_side := VBoxContainer.new()
	map_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(map_side)
	var title := HBoxContainer.new()
	map_side.add_child(title)
	var heading := _label(title, "CINDER COAST", 25)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scale_button = _button(title, "Region map", _switch_scale)
	_board = MAP.new()
	_board.drive = drive
	_board.clip_contents = true
	_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_side.add_child(_board)

	var travel := VBoxContainer.new()
	travel.custom_minimum_size.x = 270
	travel.add_theme_constant_override("separation", 10)
	columns.add_child(travel)
	_label(travel, "FAST TRAVEL", 22)
	_count = _label(travel, "", 15)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	travel.add_child(scroll)
	var garages := VBoxContainer.new()
	garages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(garages)
	for index in range(drive.route.sites.size()):
		var site: Dictionary = drive.route.sites[index]
		if not site["garage"]:
			continue
		var shortcut := _button(garages, site["name"], _travel.bind(index))
		shortcut.set_meta("site", site["id"])
		_buttons.append(shortcut)

	_label(travel, "Drive to a garage to unlock it.", 15)
	_button(travel, "Return to Garage / Part Lab", _return_to_garage)
	_resume = _button(travel, "Back to drive", func() -> void: closed.emit())
	hide()


func present() -> void:
	for button in _buttons:
		button.disabled = not drive.progress.discovered.has(button.get_meta("site"))
	_count.text = "%d / %d sites discovered" % [
		drive.progress.discovered.size(), drive.route.sites.size(),
	]
	_board.queue_redraw()
	show()
	_resume.grab_focus()


func _switch_scale() -> void:
	_board.street_view = not _board.street_view
	_scale_button.text = "Region map" if _board.street_view else "Street map"
	_board.queue_redraw()


func _travel(index: int) -> void:
	if drive.travel_to(index):
		closed.emit()


func _return_to_garage() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://garage/garage.tscn")


func _label(parent: Node, value: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


func _button(parent: Node, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 38.0
	button.pressed.connect(action)
	parent.add_child(button)
	return button
