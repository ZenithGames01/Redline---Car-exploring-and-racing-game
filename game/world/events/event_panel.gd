extends Control

const PALE := Color("#f1eee5")
const MUTED := Color("#afbfcd")
const MINT := Color("#83ead7")
const ORANGE := Color("#ffa580")
const RIVAL_PACES := [1.18, 1.0, 0.91, 0.84]

var race: Node3D
var menu_open := false

var _hud: PanelContainer
var _clock: Label
var _status: Label
var _heading: Label
var _menu: CenterContainer
var _difficulty: OptionButton
var _result: CenterContainer
var _result_name: Label
var _result_time: Label
var _result_details: Label
var _retry: Button
var _return: Button
var _daily: Button
var _daily_run: EventChallenge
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
		var best: float = race.best_for(course)
		_records[index].text = "Personal best   " + (course.metric_text(best) if best > 0.0 else "—")
	var day := floori(Time.get_unix_time_from_system() / 86400.0)
	_daily_run = EventChallenge.daily(day)
	var daily_course: CoastEvent = race.find_course(_daily_run.legs[0])
	_daily.text = "Daily Challenge  ·  " + daily_course.title
	var best: String = CampaignState.profile.medals.get(_daily_run.id, "")
	if not best.is_empty():
		_daily.text += "  /  " + best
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
	var body := _modal(_menu, Vector2(880, 0))
	var header := HBoxContainer.new()
	body.add_child(header)
	var title := _label(header, "CINDER COAST EVENTS", 28, PALE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(header, "Quay Runner pace", 16, MUTED)
	_difficulty = OptionButton.new()
	_difficulty.custom_minimum_size = Vector2(112, 39)
	for item in ["Easy", "Normal", "Hard", "Expert"]:
		_difficulty.add_item(item)
	_difficulty.select(1)
	_difficulty.item_selected.connect(func(index: int) -> void: race.rival_pace = RIVAL_PACES[index])
	header.add_child(_difficulty)
	var featured := HBoxContainer.new()
	body.add_child(featured)
	_daily = _button(featured, "Daily Challenge", _begin_daily)
	_daily.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rush := _button(featured, "Redline Rush  ·  Three events", _begin_rush)
	rush.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rush.tooltip_text = "Earn a medal in each course to move on. Restart to try the full chain again."
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 475
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	body.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 7)
	scroll.add_child(grid)
	for index in range(race.courses.size()):
		var course: CoastEvent = race.courses[index]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _style(Color("#222f40"), 7, 8))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)
		var lines := VBoxContainer.new()
		lines.add_theme_constant_override("separation", 1)
		card.add_child(lines)
		var meters := roundi(course.length_metres())
		var layout := "%d laps" % course.laps if course.laps > 1 else "%d gates" % course.gates.size()
		_label(lines, "%s    /    %d m    /    %s" % [course.type, meters, layout], 14, MINT)
		var choice := _button(lines, course.title, _begin.bind(index))
		_launch_buttons.append(choice)
		var metrics := HBoxContainer.new()
		lines.add_child(metrics)
		var gold := _label(metrics, "Gold   " + course.metric_text(course.targets[0]), 15, MUTED)
		gold.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_records.append(_label(metrics, "", 15, MUTED))
	_button(body, "Back to free roam", close_events)
	_menu.hide()


func _build_result() -> void:
	_result = CenterContainer.new()
	var body := _modal(_result, Vector2(468, 0))
	_label(body, "RESULTS", 15, MINT)
	_result_name = _label(body, "", 29, PALE)
	_result_time = _label(body, "", 38, PALE)
	_result_details = _label(body, "", 17, MUTED)
	_retry = _button(body, "Retry event", _retry_run)
	_return = _button(body, "Return to free roam", _continue_result)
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


func _begin_daily() -> void:
	close_events()
	race.begin_challenge(_daily_run)


func _begin_rush() -> void:
	close_events()
	race.begin_challenge(EventChallenge.rush())


func _continue_result() -> void:
	if race.challenge != null and race.challenge.has_next():
		_result.hide()
		get_tree().paused = false
		race.advance_challenge()
	else:
		dismiss_result()


func _retry_run() -> void:
	_result.hide()
	get_tree().paused = false
	race.retry()


func _refresh() -> void:
	_hud.visible = race.stage == race.Stage.COUNTDOWN or race.stage == race.Stage.RUN
	if not _hud.visible:
		return
	_heading.text = race.current.title.to_upper()
	if race.challenge != null:
		var run: EventChallenge = race.challenge
		_heading.text = ("%s %d/%d   ·   " % [run.title, run.leg + 1, run.legs.size()]) + _heading.text
	if race.stage == race.Stage.COUNTDOWN:
		var value: float = race.countdown
		_clock.text = str(ceili(value))
		_status.text = _start_prompt()
		_status.add_theme_color_override("font_color", MUTED)
		return
	_clock.text = "GO" if race.elapsed < 0.55 else CoastEvent.time_text(race.elapsed)
	var status := "Checkpoint %d / %d" % [race.next_gate + 1, race.current.gates.size()]
	if race.current.laps > 1:
		status = "Lap %d / %d   ·   " % [race.lap, race.current.laps] + status
		if race.turn_distance < 55.0:
			status += "   /   Right turn %d m" % roundi(race.turn_distance)
	if race.current.is_drift:
		_clock.text = "%d pts   ×%d" % [roundi(race.drift.score), race.drift.multiplier]
	if race.current.metric == "parking" and race.next_gate == race.current.gates.size():
		status = "Stop inside the bay, facing forward"
		_clock.text = "PARK"
		if race.precision.parking_hold > 0.0:
			_clock.text = "%.1f s" % maxf(0.0, PrecisionRun.PARKING_HOLD - race.precision.parking_hold)
			status = "Hold still"
	elif race.current.metric == "economy":
		_clock.text = "%d / 100" % floori(race.precision.economy(race.elapsed))
		status += "   /   %d km/h limit   /   %.0f s left" % [
			CoastEvent.ECO_LIMIT, maxf(0.0, CoastEvent.ECO_BUDGET - race.elapsed)]
		if absf(race.drive.car.speed) * 3.6 > CoastEvent.ECO_LIMIT + 1.0:
			status = "Above the %d km/h limit" % CoastEvent.ECO_LIMIT
	elif race.current.metric == "cargo":
		_clock.text = "%d%% intact" % roundi(race.package_intact)
	elif race.current.metric == "speed":
		_clock.text = "%d km/h" % roundi(absf(race.drive.car.speed) * 3.6)
		if is_finite(race.brake_cap):
			status += "   /   Brakes %d°C peak" % roundi(race.peak_brake)
	elif race.current.type == "DRAG" and race.drive.car.rpm > race.drive.car.rpm_limit - 600:
		status += "   /   SHIFT" if race.drive.car.gearbox != RedlineCar.Gearbox.AUTOMATIC else ""
	if race.ghost != null:
		status += "   /   Best ghost"
	elif race.drive.car.draft_factor > 0.08:
		status += "   /   Slipstream"
	elif race.rival != null and race.current.laps == 1:
		status += "   /   " + race.rival_name
	if race.wrong_way:
		status = "WRONG WAY   /   Return to the highlighted gate"
		_status.add_theme_color_override("font_color", ORANGE)
	else:
		_status.add_theme_color_override("font_color", MUTED)
	_status.text = status


func _start_prompt() -> String:
	if race.current.is_drift:
		return "Space / A handbrake"
	if race.current.slalom:
		return "Follow the alternating gates"
	match race.current.metric:
		"parking":
			return "Cross both gates and stop in the marked bay"
		"economy":
			return "Use gentle throttle and stay below 65 km/h"
	return "Hold for the start"


func _present_result() -> void:
	var course: CoastEvent = race.current
	var seconds: float = race.elapsed
	var value: float = race.result_value
	var best: float = race.best_for(course)
	_result_name.text = race.story_heat.get("name", course.title)
	_result_time.text = course.metric_text(value)
	var award := course.medal(value)
	if race.story_heat.has("lead"):
		award += "   /   %+.2f s to %s" % [seconds - race.rival.finish_seconds, race.rival_name]
	elif race.rival != null:
		var won: bool = not race.rival.finished or seconds <= race.rival.finish_seconds
		var outcome: String = "You beat the rival" if won else race.rival_name + " won"
		award += "   /   " + outcome
	var record := "Best   " + course.metric_text(best) if best > 0.0 else ""
	if race.new_best:
		record = "New personal best" if race.result_saved else "Personal best for this session"
	var story: bool = not race.story_heat.is_empty()
	if story:
		record = "Story objective cleared" if race.story_goal_met() else "Try another run"
	_retry.text = "Retry event"
	_return.text = "Continue story" if story else "Return to free roam"
	var run: EventChallenge = race.challenge
	if run != null:
		record = _challenge_result(run)
	if story and is_finite(race.brake_cap):
		record += "\nPeak brakes %d°C   /   Limit %d°C" % [race.peak_brake, race.brake_cap]
	if race.earned_credits > 0:
		record += "\n+%d credits" % race.earned_credits
	if course.metric == "economy":
		var run_stats: PrecisionRun = race.precision
		record += "\nPoints lost   Energy %.1f   /   Time %.1f   /   Route %.1f" % [
			run_stats.use_penalty(), run_stats.delay_penalty(seconds), run_stats.route_penalty()]
	_result_details.text = award + "\n" + record
	race.drive.stop_feedback()
	get_tree().set_deferred("paused", true)
	_result.show()
	if (story and race.story_goal_met()) or (run != null and run.last_medal > 0):
		_return.grab_focus()
	else:
		_retry.grab_focus()


func _challenge_result(run: EventChallenge) -> String:
	if run.legs.size() > 1:
		_retry.text = "Restart Rush"
	if run.has_next():
		_return.text = "Start next event"
		return "%d of %d stages cleared" % [run.leg + 1, run.legs.size()]
	if run.complete():
		return "%s complete   /   %s" % [run.title, run.reward_medal()]
	return "Earn Bronze or better to clear this stage."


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
