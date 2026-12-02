extends Control

const PROTOTYPE := preload("res://assets/ignition_prototype.glb")
const CREAM := Color("#f4eee7")
const MUTED := Color("#becbd4")
const MINT := Color("#83ead7")
const DIRECTIONS := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]

var coast: Node3D
var race: Node3D
var menu_open := false

var _goal: Label
var _tracking_panel: PanelContainer
var _modal: CenterContainer
var _chapter: Label
var _title: Label
var _line: Label
var _subtitle: PanelContainer
var _wallet: Label
var _buttons: VBoxContainer
var _primary: Button
var _driver: LineEdit
var _pronouns: OptionButton
var _voice: OptionButton
var _scene_camera: Camera3D
var _prototype: Node3D
var _marker: Label3D
var _note_location := Vector3.ZERO
var _collecting := false
var _open_journal := false
var _journal_page := 0
var _line_index := 0
var _scene_lines: Array = []


func configure(session: Node3D) -> void:
	coast = session
	race = coast.events
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_build()
	Preferences.changed.connect(_apply_subtitles)
	_apply_subtitles()
	_scene_camera = Camera3D.new()
	_scene_camera.fov = 48.0
	coast.add_child(_scene_camera)
	race.finished.connect(_record_heat)
	race.story_returned.connect(open.call_deferred)
	race.story_left.connect(_apply_prep)
	_apply_prep()
	_track_beat()


func open() -> void:
	if race.active():
		return
	_open_journal = false
	_collecting = false
	_open_scene(CampaignState.current())


func close() -> void:
	if _collecting:
		_finish_note()
	menu_open = false
	_modal.hide()
	coast.camera.make_current()
	coast.get_node("Hud").set_story_readouts(true)
	if is_instance_valid(_prototype):
		_prototype.queue_free()
		_prototype = null
	get_tree().paused = false


func _physics_process(_delta: float) -> void:
	_tracking_panel.visible = not menu_open and not race.active() and not get_tree().paused
	if not _tracking_panel.visible:
		return
	var beat := CampaignState.current()
	if beat.has("note"):
		var offset: Vector3 = _note_location - coast.car.position
		var range_metres := offset.length()
		var sector := posmod(roundi(atan2(offset.x, -offset.z) / (PI * 0.25)), DIRECTIONS.size())
		_goal.text = "%s  ·  %d m %s\nK / D-pad Right opens story" % [
			beat.note.title, roundi(range_metres), DIRECTIONS[sector],
		]
		if range_metres < 6.5:
			_collect_note.call_deferred()


func _open_scene(beat: Dictionary) -> void:
	menu_open = true
	_tracking_panel.hide()
	coast.get_node("Hud").set_story_readouts(false)
	coast.stop_feedback()
	get_tree().paused = true
	_modal.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_modal.show()
	_scene_lines = []
	_line_index = 0
	if not beat.is_empty():
		var trigger := "note_collected" if _collecting else "briefing"
		for entry: Dictionary in beat.dialogue:
			if entry.trigger == trigger or beat.kind == "restore" \
					or CampaignState.chosen(entry.trigger):
				_scene_lines.append(entry)
		if beat.kind in ["restore", "choice", "end"] or _collecting:
			_frame_car(beat.kind == "restore")
	_refresh_scene(beat)
	print_verbose("REDLINE Story ready")


func _refresh_scene(beat: Dictionary) -> void:
	var profile := CampaignState.profile
	_wallet.text = "%d credits   /   %d reputation" % [profile.credits, profile.reputation]
	if not profile.name.is_empty():
		_wallet.text = profile.name + "   /   " + _wallet.text
	if not CampaignState.saved:
		_wallet.text += "   /   Session only"
	_chapter.text = beat.get("chapter", "CINDER COAST")
	_title.text = beat.get("title", "Cinder Coast campaign complete")
	_driver.get_parent().visible = beat.get("kind") == "restore"
	for child in _buttons.get_children():
		_buttons.remove_child(child)
		child.queue_free()
	_primary = null
	if _open_journal:
		_show_journal()
	elif _line_index + 1 < _scene_lines.size():
		_show_line()
		_primary = _button("Next", func() -> void:
			_line_index += 1
			_refresh_scene(beat))
	else:
		_offer_actions(beat)
	if _primary != null:
		_primary.grab_focus()
	if not _open_journal:
		_button("Return to driving", close)


func _show_line() -> void:
	var entry: Dictionary = _scene_lines[_line_index]
	_line.text = "%s\n%s" % [entry.speaker, entry.line]
	if entry.speaker == "Rina":
		coast.sound.radio_chime()


func _offer_actions(beat: Dictionary) -> void:
	_line.text = ""
	if not _scene_lines.is_empty():
		_show_line()
	match beat.get("kind", ""):
		"restore":
			_primary = _button("Fit starter brake pads", _restore)
		"race":
			_line.text += "\n\n" + _heat_goal(_selected_heat(beat))
			_primary = _button("Start " + beat.title, _start_heat.bind(false))
			if CampaignState.profile.misses >= 2:
				_button("Start with a wider qualifying margin", _start_heat.bind(true))
			_offer_shop()
		"note":
			if _collecting:
				_primary = _button("Save lap note", _continue_after_note)
			else:
				_line.text += "\n\n" + beat.note.hint
				_primary = _button("Track the recording", close)
				if beat.note.has("arrival"):
					_button("Travel to Salt Flats Workshop", _arrive.bind(beat.note.arrival))
		"choice":
			_offer_choices(beat)
		"end":
			_primary = _button("File Ada’s schedule", _end)
		_:
			if CampaignState.chosen("cooperative"):
				_line.text = "The crews have a workshop and a place on the grid."
			else:
				_line.text = "Ada’s work order is back on the bench. The Prototype is yours to finish."
			_primary = _button("Continue exploring", close)
	if not CampaignState.profile.notes.is_empty() and not _collecting:
		_button("Read collected lap notes", _toggle_journal)


func _offer_choices(beat: Dictionary) -> void:
	if not beat.has("options"):
		_primary = _button("Share your build · Borrow sport tires", _choose.bind("setup"))
		_button("Keep your setup private · Get pace notes", _choose.bind("notes"))
		return
	for entry: Dictionary in beat.options:
		var option := _button(entry.label, _choose.bind(entry.id, beat.choice))
		if _primary == null:
			_primary = option


func _selected_heat(beat: Dictionary) -> Dictionary:
	var heat: Dictionary = beat.heat.duplicate()
	if beat.has("variant_choice"):
		var key: String = CampaignState.profile.choices.get(beat.variant_choice, "")
		heat.merge(beat.get("variants", {}).get(key, {}), true)
	return heat


func _heat_goal(heat: Dictionary) -> String:
	var target: float = heat.target
	if heat.has("lead"):
		if CampaignState.profile.support == "notes":
			target += 3.0
		return "Finish no more than %d seconds behind Kenji." % target
	if heat.has("rival_margin"):
		return "Finish within %d seconds of the rival." % heat.rival_margin
	if is_zero_approx(target):
		return "Cross every checkpoint to qualify."
	if heat.course == "salt_speed":
		var speed := "Cross the final gate at %d km/h or faster." % target
		if heat.has("brake_cap"):
			speed += " Keep the brakes below %d°C." % heat.brake_cap
		return speed
	if heat.course == "pine_delivery":
		return "Deliver the recorder at least %d%% intact." % target
	return "Finish within %s to qualify." % CoastEvent.time_text(target)


func _offer_shop() -> void:
	var profile := CampaignState.profile
	if profile.step < 3:
		return
	for id: String in CampaignState.PRICES:
		var cost: int = CampaignState.PRICES[id]
		if not profile.prep.has(id):
			var part: String = GarageState.catalog.parts[id]["name"]
			var purchase := _button("%s · %d credits" % [part, cost], _buy.bind(id))
			purchase.disabled = profile.credits < cost


func _show_journal() -> void:
	_title.text = "Lap notes"
	var pages := PackedStringArray()
	for beat: Dictionary in CampaignState.beats:
		if not beat.has("note") or not CampaignState.profile.notes.has(beat.note.id):
			continue
		for entry: Dictionary in beat.dialogue:
			if entry.trigger == "note_collected":
				pages.append("%s\n%s" % [beat.note.title, entry.line])
	_line.text = pages[_journal_page]
	if _journal_page + 1 < pages.size():
		_primary = _button("Next lap note", _turn_page.bind(1))
	if _journal_page > 0:
		_button("Previous lap note", _turn_page.bind(-1))
	var back := _button("Back to briefing", _toggle_journal)
	if _primary == null:
		_primary = back


func _turn_page(step: int) -> void:
	_journal_page += step
	_refresh_scene(CampaignState.current())


func _toggle_journal() -> void:
	_open_journal = not _open_journal
	_journal_page = 0
	_refresh_scene(CampaignState.current())


func _restore() -> void:
	CampaignState.restore(_driver.text, _pronouns.text, _voice.text)
	_apply_prep()
	_track_beat()
	close()
	open()


func _choose(choice: String, slot := "") -> void:
	if slot.is_empty():
		CampaignState.set_support(choice)
	else:
		CampaignState.choose(slot, choice)
	_apply_prep()
	_track_beat()
	close()
	open()


func _buy(id: String) -> void:
	if CampaignState.buy(id):
		_apply_prep()
		_refresh_scene(CampaignState.current())


func _end() -> void:
	CampaignState.advance()
	_track_beat()
	close()
	open()


func _arrive(garage_id: String) -> void:
	close()
	coast.story_arrival(garage_id)


func _start_heat(assisted: bool) -> void:
	var beat := CampaignState.current()
	var heat := _selected_heat(beat)
	heat["name"] = beat.title
	heat["step"] = CampaignState.profile.step
	if heat.has("lead") and CampaignState.profile.support == "notes":
		heat["target"] = float(heat.target) + 3.0
	if assisted:
		if heat.has("rival_margin"):
			heat["rival_margin"] = float(heat.rival_margin) + 25.0
		elif heat.course in ["salt_speed", "pine_delivery"]:
			heat["target"] = maxf(0.0, float(heat.target) - 25.0)
		else:
			heat["target"] = float(heat.target) + 35.0
	_apply_prep(heat)
	close()
	race.begin_story(heat)


func _record_heat() -> void:
	if race.story_heat.get("step") != CampaignState.profile.step:
		return
	if race.story_goal_met():
		CampaignState.advance()
		_track_beat()
	else:
		CampaignState.miss_heat()


func _collect_note() -> void:
	if menu_open or get_tree().paused or not CampaignState.current().has("note"):
		return
	_collecting = true
	_open_scene(CampaignState.current())


func _continue_after_note() -> void:
	close()
	open()


func _finish_note() -> void:
	_collecting = false
	CampaignState.advance()
	_track_beat()


func _track_beat() -> void:
	if is_instance_valid(_marker):
		_marker.queue_free()
		_marker = null
	var beat := CampaignState.current()
	_goal.text = "%s\nK / D-pad Right opens story" % beat.get("title", "Campaign ledger")
	if not beat.has("note"):
		return
	var note: Dictionary = beat.note
	if note.has("z"):
		_note_location = coast.route.points[coast.route.index_at_z(note.z)]
	else:
		_note_location = Vector3(note.location[0], note.location[1], note.location[2])
	_marker = Label3D.new()
	_marker.text = "◆  ADA’S RECORDING"
	_marker.font_size = 75
	_marker.pixel_size = 0.012
	_marker.modulate = MINT
	_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_marker.position = _note_location + Vector3.UP * 2.1
	coast.add_child(_marker)


func _apply_prep(heat: Dictionary = {}) -> void:
	var build := GarageState.active_build()
	var installed: Dictionary = build["installed"].duplicate()
	var profile := CampaignState.profile
	if profile.prep.has("brake_kit"):
		installed["Brakes"] = "brake_kit"
	elif profile.prep.has("brake_pad") and not installed.has("Brakes"):
		installed["Brakes"] = "brake_pad"
	if profile.prep.has("tire_sport") or profile.support == "setup":
		installed["Tires"] = "tire_sport"
	var tune: Dictionary = build["tune"].duplicate()
	if heat.get("course") == "salt_speed":
		if CampaignState.chosen("long_gears"):
			tune["Gear ratio scale"] = 0.92
		elif CampaignState.chosen("low_drag"):
			installed.erase("Rear Aero")
			installed.erase("Front Aero")
		if CampaignState.chosen("dex") and not installed.has("Brakes"):
			installed["Brakes"] = "brake_pad"
	var stats := GarageState.catalog.stats_for(GarageState.selected_car, installed, tune)
	if heat.has("pi_cap"):
		var power := DynoModel.measure(stats)
		if CarCatalog.performance_index(stats, power.kw) > int(heat.pi_cap):
			stats = GarageState.catalog.stats_for(GarageState.selected_car)
	coast.car.apply_build(stats)



func _frame_car(show_prototype: bool) -> void:
	var car: Node3D = coast.car
	var subject := car.position
	if show_prototype:
		_prototype = PROTOTYPE.instantiate()
		_prototype.position = car.position + car.basis.x * 4.1 - Vector3.UP * 0.65
		_prototype.basis = car.basis
		coast.add_child(_prototype)
		subject = _prototype.position
		_scene_camera.position = car.position - car.basis.x * 4.2 + car.basis.z * 7.5
	else:
		_scene_camera.position = car.position + car.basis.x * 3.1 + car.basis.z * 6.8
	_scene_camera.position += Vector3.UP * 2.5
	_scene_camera.look_at(subject - Vector3.UP * 0.45)
	_scene_camera.make_current()
	_modal.anchor_top = 1.0
	_modal.offset_top = -390
	_modal.offset_bottom = -24


func _build() -> void:
	_tracking_panel = PanelContainer.new()
	_tracking_panel.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	_tracking_panel.position += Vector2(-346, 23)
	_tracking_panel.custom_minimum_size.x = 324
	_tracking_panel.add_theme_stylebox_override("panel", _style(Color("#182230ee"), 9, 10))
	add_child(_tracking_panel)
	_goal = _label(_tracking_panel, 15, MINT)
	_tracking_panel.hide()
	_modal = CenterContainer.new()
	add_child(_modal)
	_modal.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var card := PanelContainer.new()
	card.custom_minimum_size.x = 645
	card.add_theme_stylebox_override("panel", _style(Color("#151f2cfa"), 11, 24))
	_modal.add_child(card)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	card.add_child(body)
	_chapter = _label(body, 16, MINT)
	_title = _label(body, 31, CREAM)
	_subtitle = PanelContainer.new()
	body.add_child(_subtitle)
	_line = _label(_subtitle, 19, CREAM)
	_line.custom_minimum_size = Vector2(590, 70)
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_build_identity(body)
	_wallet = _label(body, 15, MUTED)
	_buttons = VBoxContainer.new()
	body.add_child(_buttons)
	_modal.hide()


func _apply_subtitles() -> void:
	var size: int = [16, 19, 24][Preferences.values.subtitle_size]
	_line.add_theme_font_size_override("font_size", size)
	var tint := Color("#101720") if Preferences.values.subtitle_backdrop else Color.TRANSPARENT
	_subtitle.add_theme_stylebox_override("panel", _style(tint, 6, 7))


func _build_identity(body: VBoxContainer) -> void:
	var fields := HBoxContainer.new()
	body.add_child(fields)
	_driver = LineEdit.new()
	_driver.placeholder_text = "Driver name"
	_driver.max_length = 24
	_driver.custom_minimum_size.x = 205
	fields.add_child(_driver)
	_pronouns = _choice(fields, ["They / them", "She / her", "He / him"], "Pronouns")
	_voice = _choice(fields, ["Low", "High"], "Voice preference")


func _choice(fields: HBoxContainer, entries: Array, caption: String) -> OptionButton:
	_label(fields, 15, MUTED).text = caption
	var choice := OptionButton.new()
	for entry: String in entries:
		choice.add_item(entry)
	fields.add_child(choice)
	return choice


func _label(parent: Node, font_size: int, tint: Color) -> Label:
	var item := Label.new()
	item.add_theme_color_override("font_color", tint)
	item.add_theme_font_size_override("font_size", font_size)
	parent.add_child(item)
	return item


func _button(title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 36
	button.pressed.connect(action)
	_buttons.add_child(button)
	return button


func _style(tint: Color, radius: int, padding: int) -> StyleBoxFlat:
	var panel := StyleBoxFlat.new()
	panel.bg_color = tint
	panel.set_corner_radius_all(radius)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		panel.set_content_margin(side, padding)
	return panel
