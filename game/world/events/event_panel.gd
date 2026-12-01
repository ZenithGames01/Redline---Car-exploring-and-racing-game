extends Control

const PALE := Color("#f1eee5")
const MUTED := Color("#afbfcd")
const MINT := Color("#83ead7")
const ORANGE := Color("#ffa580")

var race: Node3D
var menu_open := false

var _hud: PanelContainer
var _clock: Label
var _status: Label
var _heading: Label
var _menu: CenterContainer
var _list: VBoxContainer
var _result: CenterContainer
var _result_name: Label
var _result_time: Label
var _result_details: Label
var _retry: Button
var _launch_buttons: Array[Button] = []
var _records: Array[Label] = []


func configure(session: Node3D) -> void:
	race = session
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_hud()
	_build_menu()
	_build_result()
	race.updated.connect(_refresh)
	race.finished.connect(_present_result)
	_refresh()


func _process(_delta: float) -> void:
	if _hud != null and _hud.visible and not get_tree().paused:
		_refresh()


func show_events() -> void:
	if race.active():
		return
	for index in range(_records.size()):
		var course: CoastEvent = race.courses[index]
		var best: float = race.records.best(course.id, race.car_id)
		_records[index].text = "Personal best   " + (CoastEvent.time_text(best) if best > 0.0 else "—")
	get_tree().paused = true
	race.drive.stop_feedback()
	menu_open = true
	_menu.show()
	_launch_buttons[0].grab_focus()
	print_verbose("REDLINE Coast Events menu ready")


func close_events() -> void:
	_menu.hide()
	menu_open = false
	get_tree().paused = false


func dismiss_result() -> void:
	if _result.visible:
		_result.hide()
		race.leave()
		get_tree().paused = false


func _build_hud() -> void:
	_hud = PanelContainer.new()
	add_child(_hud)
	_hud.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_hud.position += Vector2(-194, 24)
	_hud.custom_minimum_size = Vector2(388, 108)
	_hud.add_theme_stylebox_override("panel", _style(Color("#182230ee"), 10, 10))
	var entries := VBoxContainer.new()
	_hud.add_child(entries)
	_heading = _label(entries, "", 16, MINT)
	_clock = _label(entries, "", 33, PALE)
	_status = _label(entries, "", 15, MUTED)
	for row in [_heading, _clock, _status]:
		row.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud.hide()


func _build_menu() -> void:
	_menu = CenterContainer.new()
	_list = _modal(_menu, Vector2(516, 0))
	_label(_list, "CINDER COAST EVENTS", 28, PALE)
	for index in range(race.courses.size()):
		var course: CoastEvent = race.courses[index]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _style(Color("#222f40"), 7, 10))
		_list.add_child(card)
		var lines := VBoxContainer.new()
		card.add_child(lines)
		var meters := roundi(course.length_metres())
		_label(lines, "%s    /    %d m    /    %d checkpoints" % [
			course.type, meters, course.gates.size(),
		], 14, MINT)
		var choice := _button(lines, course.title, _begin.bind(index))
		_launch_buttons.append(choice)
		var gold := _label(lines, "Gold target   " + CoastEvent.time_text(course.targets[0]), 15, MUTED)
		_records.append(_label(lines, "", 15, MUTED))
		gold.tooltip_text = "Earn a medal by beating the event's time target."
	_label(_list, "The course closes to traffic during an event.", 15, MUTED)
	_button(_list, "Back to free roam", close_events)
	_menu.hide()


func _build_result() -> void:
	_result = CenterContainer.new()
	var body := _modal(_result, Vector2(468, 0))
	_label(body, "RESULTS", 15, MINT)
	_result_name = _label(body, "", 29, PALE)
	_result_time = _label(body, "", 38, PALE)
	_result_details = _label(body, "", 17, MUTED)
	_retry = _button(body, "Retry event", _retry_run)
	_button(body, "Return to free roam", dismiss_result)
	_result.hide()


func _modal(shell: CenterContainer, minimum: Vector2) -> VBoxContainer:
	add_child(shell)
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.color = Color("#1016219a")
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	move_child(dim, shell.get_index())
	shell.visibility_changed.connect(func() -> void: dim.visible = shell.visible)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = minimum
	panel.add_theme_stylebox_override("panel", _style(Color("#151f2c"), 12, 22))
	shell.add_child(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 9)
	panel.add_child(body)
	return body


func _begin(index: int) -> void:
	close_events()
	race.begin(index)


func _retry_run() -> void:
	_result.hide()
	get_tree().paused = false
	race.retry()


func _refresh() -> void:
	_hud.visible = race.stage == race.Stage.COUNTDOWN or race.stage == race.Stage.RUN
	if not _hud.visible:
		return
	_heading.text = race.current.title.to_upper()
	if race.stage == race.Stage.COUNTDOWN:
		var value: float = race.countdown
		_clock.text = str(ceili(value))
		_status.text = "Hold for the start"
		return
	_clock.text = "GO" if race.elapsed < 0.55 else CoastEvent.time_text(race.elapsed)
	var status := "Checkpoint %d / %d" % [race.next_gate + 1, race.current.gates.size()]
	if race.ghost != null:
		status += "   /   Best ghost"
	elif race.rival != null:
		status += "   /   Quay Runner"
	if race.wrong_way:
		status = "WRONG WAY   /   Return to the highlighted gate"
		_status.add_theme_color_override("font_color", ORANGE)
	else:
		_status.add_theme_color_override("font_color", MUTED)
	_status.text = status


func _present_result() -> void:
	var course: CoastEvent = race.current
	var seconds: float = race.elapsed
	var best: float = race.records.best(course.id, race.car_id)
	_result_name.text = course.title
	_result_time.text = CoastEvent.time_text(seconds)
	var award := course.medal(seconds)
	if course.has_rival:
		var won: bool = not race.rival.finished or seconds <= race.rival.finish_seconds
		var outcome := "You beat the rival" if won else "Quay Runner won"
		award += "   /   " + outcome
	var record := "Best   " + CoastEvent.time_text(best)
	if race.new_best:
		record = "New personal best" if race.result_saved else "Personal best for this session"
	_result_details.text = award + "\n" + record
	race.drive.stop_feedback()
	get_tree().set_deferred("paused", true)
	_result.show()
	_retry.grab_focus()


func _label(parent: Node, content: String, size_px: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = content
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", tint)
	parent.add_child(label)
	return label


func _button(parent: Node, content: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = content
	button.custom_minimum_size.y = 39
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _style(tint: Color, radius: int, padding: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = tint
	style.set_corner_radius_all(radius)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		style.set_content_margin(side, padding)
	return style
