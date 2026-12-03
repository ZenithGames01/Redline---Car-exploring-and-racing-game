extends Control

const SHOWROOM := preload("res://garage/garage_showroom.gd")
const CHART := preload("res://garage/dyno_chart.gd")
const PAPER := Color("#f5efe6")
const MUTED := Color("#adbbcd")
const ACCENT := Color("#ff866d")

var _cars: OptionButton
var _slots: OptionButton
var _parts: OptionButton
var _profile: Label
var _part_summary: Label
var _installed: Label
var _feedback: Label
var _comparison: Label
var _score: Label
var _power: Label
var _dyno: Control
var _showroom: SubViewportContainer
var _save_timer: Timer
var _current_ids: Array[String] = []
var _sliders: Dictionary[String, HSlider] = {}
var _values: Dictionary[String, Label] = {}


func _ready() -> void:
	if not GarageState.ready_to_drive:
		var message := VBoxContainer.new()
		add_child(message)
		message.position = Vector2(24, 24)
		message.add_child(_label("The car and parts catalog could not load.", 18, PAPER))
		_add_button(message, "Back to title", _leave_without_save).grab_focus()
		return
	_save_timer = Timer.new()
	_save_timer.one_shot = true
	_save_timer.wait_time = 0.35
	_save_timer.timeout.connect(_save)
	add_child(_save_timer)
	_build_screen()
	_load_selection()
	_cars.grab_focus()
	print_verbose("REDLINE Garage ready")


func _build_screen() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color("#101721")
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 14)
	margin.add_child(layout)
	_build_header(layout)

	var content := HBoxContainer.new()
	content.add_theme_constant_override("separation", 14)
	content.size_flags_vertical = SIZE_EXPAND_FILL
	layout.add_child(content)
	var builder := _panel(content)
	builder.custom_minimum_size.x = 438
	_build_workbench(builder)
	var preview := _panel(content)
	preview.get_parent().size_flags_horizontal = SIZE_EXPAND_FILL
	_build_preview(preview)


func _build_header(layout: VBoxContainer) -> void:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	layout.add_child(header)
	var title := _label("REDLINE  /  GARAGE", 34, ACCENT)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(title)
	_add_button(header, "Back to title", _back_to_title)
	var explore := _add_button(header, "Explore Cinder Coast", _explore)
	explore.name = "ExploreCoast"
	var drive := _add_button(header, "Drive this build", _drive)
	drive.add_theme_color_override("font_color", ACCENT)


func _build_workbench(parent: VBoxContainer) -> void:
	_cars = OptionButton.new()
	_cars.name = "CarSelect"
	for id in CarCatalog.CAR_IDS:
		_cars.add_item(GarageState.catalog.cars[id]["name"])
	_cars.item_selected.connect(_select_car)
	parent.add_child(_cars)
	_profile = _label("", 15, MUTED)
	_profile.custom_minimum_size.y = 64
	_profile.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(_profile)

	parent.add_child(_label("PART LAB", 18, PAPER))
	var choices := HBoxContainer.new()
	parent.add_child(choices)
	_slots = OptionButton.new()
	_slots.name = "SlotSelect"
	for slot in GarageState.catalog.slots:
		_slots.add_item(slot)
	_slots.item_selected.connect(_select_slot)
	choices.add_child(_slots)
	_parts = OptionButton.new()
	_parts.name = "PartSelect"
	_parts.size_flags_horizontal = SIZE_EXPAND_FILL
	_parts.fit_to_longest_item = false
	_parts.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_parts.item_selected.connect(func(_index: int) -> void: _describe_part())
	choices.add_child(_parts)
	_installed = _label("", 14, PAPER)
	parent.add_child(_installed)
	_part_summary = _label("", 14, MUTED)
	_part_summary.custom_minimum_size.y = 40
	_part_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(_part_summary)
	var install := _add_button(parent, "Apply selected part", _apply_part)
	install.name = "ApplyPart"
	_feedback = _label("", 14, ACCENT)
	_feedback.custom_minimum_size.y = 39
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(_feedback)

	var tune_header := HBoxContainer.new()
	parent.add_child(tune_header)
	var tune_title := _label("TUNING", 18, PAPER)
	tune_title.size_flags_horizontal = SIZE_EXPAND_FILL
	tune_header.add_child(tune_title)
	_add_button(tune_header, "Reset tuning", _reset_tune)
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var tunes := VBoxContainer.new()
	tunes.size_flags_horizontal = SIZE_EXPAND_FILL
	tunes.add_theme_constant_override("separation", 9)
	scroll.add_child(tunes)
	for field: String in CarCatalog.TUNE_FIELDS:
		_add_tune(tunes, field)


func _build_preview(parent: VBoxContainer) -> void:
	var header := HBoxContainer.new()
	parent.add_child(header)
	var label := _label("BUILD PREVIEW", 18, PAPER)
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(label)
	_score = _label("", 22, ACCENT)
	header.add_child(_score)
	_showroom = SHOWROOM.new()
	_showroom.custom_minimum_size.y = 228
	_showroom.size_flags_vertical = SIZE_EXPAND_FILL
	parent.add_child(_showroom)

	var dyno_header := HBoxContainer.new()
	parent.add_child(dyno_header)
	var title := _label("DYNO", 18, PAPER)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	dyno_header.add_child(title)
	dyno_header.add_child(_label("Power  ", 14, Color("#ff876d")))
	dyno_header.add_child(_label("Torque  ", 14, Color("#8ae0e7")))
	dyno_header.add_child(_label("Dim lines: stock", 14, MUTED))
	_dyno = CHART.new()
	_dyno.custom_minimum_size.y = 114
	parent.add_child(_dyno)
	_power = _label("", 17, PAPER)
	parent.add_child(_power)
	_comparison = _label("", 15, MUTED)
	parent.add_child(_comparison)


func _add_tune(parent: VBoxContainer, field: String) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var name := _label(field, 14, PAPER)
	name.custom_minimum_size.x = 126
	row.add_child(name)
	var range_values: Array = CarCatalog.TUNE_FIELDS[field]
	var slider := HSlider.new()
	slider.min_value = range_values[0]
	slider.max_value = range_values[1]
	slider.step = range_values[3]
	slider.size_flags_horizontal = SIZE_EXPAND_FILL
	slider.value_changed.connect(_tune_changed.bind(field))
	row.add_child(slider)
	_sliders[field] = slider
	_values[field] = _label("", 13, MUTED)
	_values[field].custom_minimum_size.x = 63
	_values[field].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_values[field])


func _select_car(index: int) -> void:
	GarageState.selected_car = CarCatalog.CAR_IDS[index]
	_feedback.text = ""
	_load_selection()
	_save()


func _load_selection() -> void:
	_cars.select(CarCatalog.CAR_IDS.find(GarageState.selected_car))
	var current := GarageState.catalog.cars[GarageState.selected_car]
	_profile.text = "%s\n%s" % [current["type"], current["bio"]]
	_sync_tunes()
	_load_parts()
	_refresh_build()


func _select_slot(index: int) -> void:
	_load_parts()
	_showroom.focus_slot(_slots.get_item_text(index))


func _load_parts() -> void:
	var catalog := GarageState.catalog
	var slot := _slots.get_item_text(_slots.selected)
	var equipped: String = GarageState.active_build()["installed"].get(slot, "")
	_current_ids = [""]
	_parts.clear()
	_parts.add_item("Stock")
	for id in catalog.parts:
		if catalog.parts[id]["slot"] == slot and catalog.fits(GarageState.selected_car, id):
			_current_ids.append(id)
			_parts.add_item(catalog.part_name(id))
	_parts.select(maxi(_current_ids.find(equipped), 0))
	_describe_part()


func _describe_part() -> void:
	var slot := _slots.get_item_text(_slots.selected)
	var equipped: String = GarageState.active_build()["installed"].get(slot, "")
	var display_name := GarageState.catalog.part_name(equipped) if not equipped.is_empty() else "Stock"
	_installed.text = "Fitted   /   " + display_name
	var id := _current_ids[_parts.selected]
	if id.is_empty():
		_part_summary.text = "Factory setup for this slot. Part Lab installs are free."
		return
	var info := GarageState.catalog.parts[id]
	var unlock := GarageState.part_unlock_message(id, CampaignState.profile.reputation)
	if not unlock.is_empty():
		_part_summary.text = unlock
	elif info["unlock"] == "reputation":
		_part_summary.text = "Unlocked with reputation · Free to fit"
	else:
		_part_summary.text = "%s tier   •   %d credits list price" % [info["tier"], info["price"]]
	var requirements := PackedStringArray()
	for required: String in info["requires"]:
		requirements.append(GarageState.catalog.part_name(required))
	if not requirements.is_empty():
		_part_summary.text += "\nRequires " + ", ".join(requirements)


func _apply_part() -> void:
	var slot := _slots.get_item_text(_slots.selected)
	var issue := GarageState.install(slot, _current_ids[_parts.selected],
		CampaignState.profile.reputation)
	if not issue.is_empty():
		_feedback.text = issue
		return
	var chosen := _parts.get_item_text(_parts.selected)
	_feedback.text = "Factory part restored." if _parts.selected == 0 else "Installed %s." % chosen
	_describe_part()
	_refresh_build()
	_showroom.show_install(slot)
	_save()


func _tune_changed(value: float, field: String) -> void:
	GarageState.active_build()["tune"][field] = value
	_format_tune(field, value)
	_refresh_build()
	_save_timer.start()


func _reset_tune() -> void:
	GarageState.active_build()["tune"].clear()
	_sync_tunes()
	_refresh_build()
	_feedback.text = "Factory tuning restored."
	_save()


func _sync_tunes() -> void:
	var tune: Dictionary = GarageState.active_build()["tune"]
	for field in _sliders:
		var value := GarageState.catalog.tune_value(tune, field)
		_sliders[field].set_value_no_signal(value)
		_format_tune(field, value)


func _format_tune(field: String, value: float) -> void:
	var units := {"Tire pressure": " psi", "Camber": "°", "Toe": "°", "Ride height": " m"}
	_values[field].text = "%0.2f%s" % [value, units.get(field, "")]


func _refresh_build() -> void:
	var stock := GarageState.catalog.stats_for(GarageState.selected_car)
	var active := GarageState.stats()
	var stock_dyno := DynoModel.measure(stock)
	var active_dyno := DynoModel.measure(active)
	var score := CarCatalog.performance_index(active, active_dyno["kw"])
	var stock_score := CarCatalog.performance_index(stock, stock_dyno["kw"])
	_score.text = "CLASS %s   /   PI %d  (%+d)" % [
		CarCatalog.performance_class(score), score, score - stock_score,
	]
	_power.text = "%.0f kW (%+.0f)    /    %.0f Nm (%+.0f)" % [
		active_dyno["kw"], active_dyno["kw"] - stock_dyno["kw"],
		active_dyno["nm"], active_dyno["nm"] - stock_dyno["nm"],
	]
	_comparison.text = "%.0f kg (%+.0f)    /    Dry grip %.2f (%+.2f)    /    Final drive %.2f" % [
		active["mass"], active["mass"] - stock["mass"], active["grip"],
		active["grip"] - stock["grip"], active["final_drive"],
	]
	_dyno.show_curves(stock_dyno, active_dyno)
	_showroom.show_build(active)


func _save() -> void:
	_save_timer.stop()
	if GarageState.save_profile() != OK:
		_feedback.text = "Build is active for this session. The local save could not be written."


func _drive() -> void:
	_save()
	get_tree().change_scene_to_file("res://world/test_track.tscn")


func _explore() -> void:
	_save()
	get_tree().change_scene_to_file("res://world/coast/cinder_coast.tscn")


func _back_to_title() -> void:
	_save()
	_leave_without_save()


func _leave_without_save() -> void:
	get_tree().change_scene_to_file("res://scenes/foundation.tscn")


func _add_button(parent: Node, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 32
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _label(title: String, label_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size", label_size)
	label.add_theme_color_override("font_color", color)
	return label


func _panel(parent: Node) -> VBoxContainer:
	var frame := PanelContainer.new()
	frame.size_flags_vertical = SIZE_EXPAND_FILL
	parent.add_child(frame)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#1a2431")
	style.set_corner_radius_all(10)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		style.set_content_margin(side, 14)
	frame.add_theme_stylebox_override("panel", style)
	var inside := VBoxContainer.new()
	inside.add_theme_constant_override("separation", 9)
	frame.add_child(inside)
	return inside
