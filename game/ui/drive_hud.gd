extends CanvasLayer

const EVENT_PANEL := preload("res://world/events/event_panel.gd")
const CAMPAIGN_PANEL := preload("res://story/campaign_panel.gd")
const MAP_MENU := preload("res://world/coast/coast_map_menu.gd")
const GRAPH := preload("res://ui/telemetry_graph.gd")
const WHEEL_NAMES := ["FL", "FR", "RL", "RR"]
const CREAM := Color("#f4eee7")
const MUTED := Color("#bac5d3")
const ACCENT := Color("#ff806a")

@export var car: RedlineCar
@export var camera: Camera3D
@export var region := false

var _root: Control
var _speed: Label
var _car_name: Label
var _gear: Label
var _info: Label
var _brake_hint: Label
var _debug: PanelContainer
var _tires: Label
var _graph: Control
var _rpm: ProgressBar
var _pause: CenterContainer
var _resume: Button
var _station: OptionButton
var _view: OptionButton
var _sample_timer := 0.0
var _map_menu: CenterContainer
var _events: Control
var _campaign: Control
var _race: Node3D
var _race_pause: Button
var _notice: Label
var _notice_panel: PanelContainer
var _notice_time := 0.0
var _readouts: Array[Control] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build_header()
	_build_gauges()
	_build_debug()
	_build_pause()


func setup_region(session: Node3D) -> void:
	_race = session.events
	_events = EVENT_PANEL.new()
	_root.add_child(_events)
	_events.configure(_race)
	_map_menu = MAP_MENU.new()
	_root.add_child(_map_menu)
	_map_menu.setup(session)
	_map_menu.closed.connect(_set_map.call_deferred.bind(false))


func notify_discovery(message: String) -> void:
	_notice.text = message
	_notice_panel.show()
	_notice_time = 4.0


func setup_campaign(session: Node3D) -> void:
	_campaign = CAMPAIGN_PANEL.new()
	_root.add_child(_campaign)
	_campaign.configure(session)
	_campaign.open.call_deferred()

func set_story_readouts(enabled: bool) -> void:
	for panel in _readouts:
		panel.visible = enabled
	if not enabled:
		_notice_panel.hide()
		_debug.hide()



func _unhandled_input(event: InputEvent) -> void:
	if _campaign != null and _handle_story_menu(event):
		get_viewport().set_input_as_handled()
		return
	if region and _handle_event_menu(event):
		get_viewport().set_input_as_handled()
		return
	if region and not _race.active() and not _pause.visible \
			and event.is_action_pressed("world_map"):
		_set_map.call_deferred(not _map_menu.visible)
		get_viewport().set_input_as_handled()
		return
	if region and _map_menu.visible and event.is_action_pressed("pause"):
		_set_map.call_deferred(false)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause"):
		_set_paused.call_deferred(not get_tree().paused)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("telemetry") and not get_tree().paused:
		_debug.visible = not _debug.visible
		get_viewport().set_input_as_handled()


func _handle_story_menu(event: InputEvent) -> bool:
	var open_request := event.is_action_pressed("story_menu")
	if _campaign.menu_open and (open_request or event.is_action_pressed("pause")):
		_campaign.close.call_deferred()
		return true
	if open_request and not get_tree().paused and not _race.active():
		_campaign.open.call_deferred()
		return true
	return false


func _handle_event_menu(event: InputEvent) -> bool:
	if _events == null:
		return false
	var escape := event.is_action_pressed("pause")
	var open_request := event.is_action_pressed("event_menu")
	if _events.menu_open and (escape or open_request):
		_events.close_events.call_deferred()
		return true
	if escape and _race.stage == _race.Stage.RESULT:
		_events.dismiss_result.call_deferred()
		return true
	if open_request and not get_tree().paused and not _race.active():
		_events.show_events.call_deferred()
		return true
	return false


func _process(delta: float) -> void:
	if get_tree().paused:
		return

	_notice_time = maxf(0.0, _notice_time - delta)
	_notice_panel.visible = _notice_time > 0.0
	var kph := absf(car.speed) * 3.6
	_speed.text = "%03d" % roundi(kph)
	_gear.text = "R" if car.gear < 0 else str(car.gear)
	_rpm.value = car.rpm
	var details: String
	if region:
		var hour: float = get_parent().clock_hour
		details = "%s    %02d:%02d" % [get_parent().district, int(hour), int(fposmod(hour * 60, 60))]
	else:
		details = TrackStations.NAMES[get_parent().station]
	_info.text = "%s  /  %s\nDamage %d%%   •   Boost %d kPa" % [
		camera.CAMERA_NAMES[camera.mode], details, roundi(car.damage * 100.0), roundi(car.boost * 100.0)
	]
	_brake_hint.visible = (
		not region and car.braking_line_enabled and absf(car.position.x) < 12.0
		and car.position.z < -2180.0 and kph > 85.0
	)

	_sample_timer += delta
	if _sample_timer >= 0.05:
		_sample_timer = 0.0
		_graph.sample(kph, car.rpm, car.rpm_limit)
		if _debug.visible:
			_refresh_telemetry()


func _build_header() -> void:
	var title := _box_at(Control.PRESET_TOP_LEFT, Vector2(22, 22), Vector2(240, 84))
	_readouts.append(title.get_parent())
	title.add_child(_label("REDLINE", 33, ACCENT))
	_car_name = _label("TEST TRACK  /  IGNITION", 16, CREAM)
	title.add_child(_car_name)
	var notice := _box_at(Control.PRESET_CENTER_TOP, Vector2(-180, 23), Vector2(360, 52))
	_notice = _label("", 20, CREAM)
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.add_child(_notice)
	_notice_panel = notice.get_parent()
	_notice_panel.hide()
	_brake_hint = _label("BRAKE  ·  END OF STRAIGHT", 23, ACCENT)
	_brake_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_brake_hint.position += Vector2(-155, 24)
	_root.add_child(_brake_hint)
	_brake_hint.hide()


func update_car_name(name: String) -> void:
	_car_name.text = ("CINDER COAST  /  " if region else "TEST TRACK  /  ") + name.to_upper()
	_rpm.max_value = car.rpm_limit


func _build_gauges() -> void:
	var content := _box_at(Control.PRESET_BOTTOM_RIGHT, Vector2(-363, -181), Vector2(341, 159))
	_readouts.append(content.get_parent())
	var numbers := HBoxContainer.new()
	numbers.add_theme_constant_override("separation", 13)
	content.add_child(numbers)
	_gear = _label("1", 56, ACCENT)
	_gear.custom_minimum_size.x = 54
	numbers.add_child(_gear)
	_speed = _label("000", 56, CREAM)
	numbers.add_child(_speed)
	numbers.add_child(_label("KM/H", 15, MUTED))
	_rpm = ProgressBar.new()
	_rpm.show_percentage = false
	_rpm.min_value = 0.0
	_rpm.max_value = RedlineCar.RPM_LIMIT
	_rpm.custom_minimum_size.y = 7.0
	_rpm.add_theme_stylebox_override("fill", _panel(ACCENT, 3))
	_rpm.add_theme_stylebox_override("background", _panel(Color("#354353"), 3))
	content.add_child(_rpm)
	_info = _label("", 14, MUTED)
	content.add_child(_info)

	var hints := _box_at(Control.PRESET_BOTTOM_LEFT, Vector2(22, -98), Vector2(570, 76))
	_readouts.append(hints.get_parent())
	hints.add_child(_label("WASD DRIVE   R REVERSE   V THIRD PERSON   C VIEW   T RESET", 15, CREAM))
	var secondary := "F2 TELEMETRY   ESC STATIONS & OPTIONS"
	if region:
		secondary = "J EVENTS   M MAP   F2 TELEMETRY   ESC OPTIONS"
	hints.add_child(_label(secondary, 14, MUTED))


func _build_debug() -> void:
	_debug = PanelContainer.new()
	_debug.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_debug.position += Vector2(-442, 22)
	_debug.custom_minimum_size = Vector2(420, 0)
	_debug.add_theme_stylebox_override("panel", _panel(Color("#16202de8"), 10, 14))
	_root.add_child(_debug)
	var body := VBoxContainer.new()
	_debug.add_child(body)
	body.add_child(_label("TIRE TELEMETRY", 22, CREAM))
	_tires = _label("", 14, MUTED)
	body.add_child(_tires)
	body.add_child(_label("SPEED  /  ENGINE RPM    •    LAST 8 SECONDS", 13, CREAM))
	_graph = GRAPH.new()
	_graph.custom_minimum_size.y = 66.0
	body.add_child(_graph)
	_debug.hide()


func _refresh_telemetry() -> void:
	var rows := PackedStringArray(["%d RPM   |   %d FPS" % [car.rpm, Engine.get_frames_per_second()]])
	for index in range(car.wheels.size()):
		var wheel := car.wheels[index]
		rows.append("%s %s  ∠%+.1f°  %+.2f κ  %.1f kN" % [
			WHEEL_NAMES[index], wheel.surface.replace("_", " "),
			rad_to_deg(wheel.slip_angle), wheel.slip_ratio, wheel.load / 1000.0,
		])
		rows.append("     %d °C  /  μ %.2f  /  %+.0f mm travel" % [
			wheel.temperature, wheel.grip, wheel.travel * 1000.0,
		])
	_tires.text = "\n".join(rows)


func _build_pause() -> void:
	_pause = CenterContainer.new()
	_pause.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_pause)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 500
	panel.add_theme_stylebox_override("panel", _panel(Color("#151c27fa"), 12, 22))
	_pause.add_child(panel)
	var options := VBoxContainer.new()
	options.add_theme_constant_override("separation", 7)
	panel.add_child(options)
	options.add_child(_label("CINDER COAST OPTIONS" if region else "TEST TRACK OPTIONS", 26, CREAM))
	_resume = _button(options, "Resume", func() -> void: _set_paused.call_deferred(false))
	if region:
		_race_pause = _button(options, "Map and fast travel", _map_or_leave_event)
	else:
		_add_stations(options)
	_view = OptionButton.new()
	for camera_name in camera.CAMERA_NAMES:
		_view.add_item(camera_name)
	_view.item_selected.connect(camera.set_mode)
	options.add_child(_view)
	var gear_mode := OptionButton.new()
	for label in ["Automatic", "Sequential  Q/E • LB/RB", "Manual  X • □/X clutch"]:
		gear_mode.add_item(label)
	gear_mode.item_selected.connect(func(index: int) -> void: car.gearbox = index)
	options.add_child(gear_mode)
	_add_assist(options, "Anti-lock brakes", car.abs_enabled, "abs_enabled")
	_add_assist(options, "Traction control", car.traction_enabled, "traction_enabled")
	_add_assist(options, "Stability control", car.stability_enabled, "stability_enabled")
	_add_assist(options, "Steering assist", car.steering_assist, "steering_assist")
	if not region:
		_add_assist(options, "Braking line", car.braking_line_enabled, "braking_line_enabled")
	_add_assist(options, "Light damage", car.damage_enabled, "damage_enabled")
	var rumble := CheckButton.new()
	rumble.text = "Controller vibration"
	rumble.button_pressed = get_parent().rumble_enabled
	rumble.toggled.connect(_set_rumble)
	options.add_child(rumble)
	options.add_child(_label("Driving realism   Arcade → Simulation", 16, MUTED))
	var realism := HSlider.new()
	realism.max_value = 1.0
	realism.step = 0.05
	realism.value = car.realism
	realism.value_changed.connect(func(value: float) -> void: car.realism = value)
	options.add_child(realism)
	_button(options, "Garage / Part Lab", _return_to_garage)
	_button(options, "Return to title", _return_to_title)
	_pause.hide()


func _add_stations(options: VBoxContainer) -> void:
	_station = OptionButton.new()
	for station_name in TrackStations.NAMES:
		_station.add_item(station_name)
	options.add_child(_station)
	var station_button := _button(options, "Start at selected station", _start_station)
	station_button.name = "StartStation"


func _map_or_leave_event() -> void:
	_pause.hide()
	if _race.active():
		_race.leave()
		get_tree().set_deferred("paused", false)
	else:
		_set_map(true)


func _set_map(open: bool) -> void:
	get_tree().paused = open
	if open:
		get_parent().stop_feedback()
		_map_menu.present()
	else:
		_map_menu.hide()


func _start_station() -> void:
	get_parent().select_station(_station.selected)
	_set_paused.call_deferred(false)


func _set_rumble(enabled: bool) -> void:
	get_parent().rumble_enabled = enabled
	if not enabled:
		get_parent().stop_rumble()


func _return_to_garage() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://garage/garage.tscn")


func _return_to_title() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/foundation.tscn")


func _set_paused(paused: bool) -> void:
	get_tree().paused = paused
	_pause.visible = paused
	if paused:
		if region:
			_race_pause.text = "Leave event" if _race.active() else "Map and fast travel"
		get_parent().stop_feedback()
		if _station != null:
			_station.select(get_parent().station)
		_view.select(camera.mode)
		_resume.grab_focus()


func _add_assist(parent: VBoxContainer, text: String, enabled: bool, property: StringName) -> void:
	var toggle := CheckButton.new()
	toggle.text = text
	toggle.button_pressed = enabled
	toggle.toggled.connect(func(value: bool) -> void: car.set(property, value))
	parent.add_child(toggle)


func _button(parent: VBoxContainer, text: String, on_pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 32
	button.pressed.connect(on_pressed)
	parent.add_child(button)
	return button


func _box_at(preset: int, offset: Vector2, box_size: Vector2) -> VBoxContainer:
	var panel := PanelContainer.new()
	_root.add_child(panel)
	panel.set_anchors_and_offsets_preset(preset)
	panel.position += offset
	panel.custom_minimum_size = box_size
	panel.add_theme_stylebox_override("panel", _panel(Color("#18202ee5"), 8, 12))
	var body := VBoxContainer.new()
	panel.add_child(body)
	return body


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", font_size)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func _panel(color: Color, radius: int, margin: int = 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.content_margin_left = margin
	box.content_margin_right = margin
	box.content_margin_top = margin
	box.content_margin_bottom = margin
	return box
