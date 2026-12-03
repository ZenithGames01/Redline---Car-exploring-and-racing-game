extends Node

signal changed

const SAVE := "user://preferences.cfg"
const BUS_LABELS := ["Master", "Music", "Engine", "Effects", "Voice"]
const WEATHER := ["Dynamic", "Clear", "Rain", "Fog", "Snow"]
const WORLD_STYLES := ["Standard", "Low Poly", "High Poly"]
const DEFAULT_WORLD_STYLE := 1
const QUALITY := ["Performance", "Balanced", "High"]
const PALETTES := ["Default", "Blue and amber", "High contrast"]
const BINDINGS := {
	"accelerate": "Throttle", "brake": "Brake", "steer_left": "Steer left",
	"steer_right": "Steer right", "reverse": "Reverse", "handbrake": "Handbrake",
	"camera": "Cycle camera", "reset_car": "Reset car", "photo_mode": "Photo mode",
}
const DEFAULTS := {
	"Master": 0.85, "Music": 0.44, "Engine": 0.75, "Effects": 0.65, "Voice": 1.0,
	"quality": 1, "world_style": DEFAULT_WORLD_STYLE, "weather": 0, "hud_scale": 1.0,
	"minimal_hud": false, "palette": 0,
	"subtitle_size": 1, "subtitle_backdrop": true, "steady_camera": false,
	"one_hand": false, "show_performance": false, "tutorial_done": false,
}

var values := DEFAULTS.duplicate()
var bindings: Dictionary = {}
var _default_keys: Dictionary = {}


func _ready() -> void:
	for action: String in BINDINGS:
		_default_keys[action] = []
		for input in InputMap.action_get_events(action):
			if input is InputEventKey:
				_default_keys[action].append(input)
	load_from()
	apply()
	get_tree().root.size_changed.connect(_apply_quality)


func load_from(path: String = SAVE) -> void:
	var settings := ConfigFile.new()
	if settings.load(path) != OK or settings.get_value("save", "version", 0) != 1:
		return
	for key: String in DEFAULTS:
		var stored: Variant = settings.get_value("settings", key, DEFAULTS[key])
		if typeof(stored) == typeof(DEFAULTS[key]):
			values[key] = _limit(key, stored)
	bindings.clear()
	for action: String in BINDINGS:
		var code: Variant = settings.get_value("bindings", action, 0)
		if code is int and _valid_key(code):
			bindings[action] = code


func save_to(path: String = SAVE) -> Error:
	var settings := ConfigFile.new()
	settings.set_value("save", "version", 1)
	for key: String in values:
		settings.set_value("settings", key, values[key])
	for action: String in bindings:
		settings.set_value("bindings", action, bindings[action])
	var status := settings.save(path + ".tmp")
	if status != OK:
		return status
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".tmp"),
		ProjectSettings.globalize_path(path))


func change(key: String, value: Variant) -> void:
	values[key] = _limit(key, value)
	apply()
	save_to()


func set_key(action: String, code: int) -> String:
	if not _valid_key(code):
		return "Choose a letter, number, arrow key or Space."
	for other: StringName in InputMap.get_actions():
		if other == action or str(other).begins_with("ui_"):
			continue
		for input in InputMap.action_get_events(other):
			if input is InputEventKey and input.physical_keycode == code:
				return "That key is used by " + str(other).replace("_", " ") + "."
	bindings[action] = code
	apply()
	save_to()
	return ""


func reset() -> void:
	values = DEFAULTS.duplicate()
	bindings.clear()
	apply()
	save_to()


func apply() -> void:
	for label: String in BUS_LABELS:
		var bus := AudioServer.get_bus_index(label)
		if bus < 0:
			AudioServer.add_bus()
			bus = AudioServer.bus_count - 1
			AudioServer.set_bus_name(bus, label)
		var gain: float = values[label]
		AudioServer.set_bus_mute(bus, is_zero_approx(gain))
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(gain, 0.001)))
	for action: String in BINDINGS:
		for existing in InputMap.action_get_events(action):
			if existing is InputEventKey:
				InputMap.action_erase_event(action, existing)
		if bindings.has(action):
			var input := InputEventKey.new()
			input.physical_keycode = bindings[action]
			InputMap.action_add_event(action, input)
		else:
			for input: InputEventKey in _default_keys[action]:
				InputMap.action_add_event(action, input)
	_apply_quality()
	changed.emit()


func _apply_quality() -> void:
	var viewport := get_tree().root
	var quality: int = values.quality
	viewport.scaling_3d_scale = [0.7, 1.0, 1.0][quality]
	viewport.msaa_3d = Viewport.MSAA_2X if quality == 2 else Viewport.MSAA_DISABLED
	viewport.positional_shadow_atlas_size = 1024 if quality == 0 else 2048


func marker_colors() -> Array[Color]:
	var palettes := [
		[Color("#68f3df"), Color("#95a8b8")],
		[Color("#64c7ff"), Color("#a09383")],
		[Color("#fff16a"), Color("#8392aa")],
	]
	var pair: Array[Color] = []
	pair.assign(palettes[values.palette])
	return pair


func _limit(key: String, value: Variant) -> Variant:
	if key in BUS_LABELS:
		return clampf(value, 0.0, 1.0)
	match key:
		"world_style":
			return clampi(value, 0, WORLD_STYLES.size() - 1)
		"quality", "subtitle_size", "palette":
			return clampi(value, 0, 2)
		"weather":
			return clampi(value, 0, WEATHER.size() - 1)
		"hud_scale":
			return clampf(value, 0.80, 1.25)
	return value


func _valid_key(code: int) -> bool:
	return code in [KEY_SPACE, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN] \
		or (code >= KEY_A and code <= KEY_Z) or (code >= KEY_0 and code <= KEY_9)
