extends Node

const PATH := "user://campaign.json"
const DATA := "res://data/campaign.json"
const PRICES := {"tire_sport": 760, "brake_kit": 1520}
const EVENT_CREDITS := {"Bronze": 100, "Silver": 180, "Gold": 300}

var beats: Array = []
var profile: Dictionary = {
	"step": 0, "name": "", "pronouns": "They / them", "voice": "Low",
	"credits": 0, "reputation": 0, "notes": {}, "prep": {}, "support": "",
	"medals": {}, "misses": 0, "choices": {},
}
var saved := true


func _ready() -> void:
	var source: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	if source is Array:
		beats = source
	else:
		push_error("REDLINE could not load the campaign")
	load_from()


func load_from(path: String = PATH) -> void:
	if not FileAccess.file_exists(path):
		return
	var stored: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not stored is Dictionary or stored.get("version") != 1:
		return
	for field: String in profile:
		var value: Variant = stored.get(field)
		if typeof(value) == typeof(profile[field]):
			profile[field] = value
		elif profile[field] is int and value is float:
			profile[field] = int(value)
	profile.step = clampi(profile.step, 0, beats.size())
	profile.credits = maxi(profile.credits, 0)
	profile.reputation = maxi(profile.reputation, 0)


func current() -> Dictionary:
	return beats[profile.step] if profile.step < beats.size() else {}


func restore(driver: String, pronouns: String, voice: String) -> void:
	profile.name = driver.strip_edges().left(24)
	if profile.name.is_empty():
		profile.name = "Driver"
	profile.pronouns = pronouns
	profile.voice = voice
	profile.prep["brake_pad"] = true
	advance()


func advance() -> void:
	var beat := current()
	if beat.is_empty():
		return
	if beat.has("note"):
		profile.notes[beat.note.id] = true
	profile.step += 1
	profile.credits += int(beat.credits)
	if beat.kind != "end":
		profile.reputation += 100
	profile.misses = 0
	saved = save_to() == OK


func miss_heat() -> void:
	profile.misses += 1
	saved = save_to() == OK


func set_support(choice: String) -> void:
	profile.support = choice
	advance()


func choose(slot: String, value: String) -> void:
	profile.choices[slot] = value
	advance()


func chosen(value: String) -> bool:
	return profile.support == value or value in profile.choices.values()


func buy(id: String) -> bool:
	var cost: int = PRICES.get(id, 0)
	if cost <= 0 or profile.prep.has(id) or profile.credits < cost:
		return false
	profile.credits -= cost
	profile.prep[id] = true
	saved = save_to() == OK
	return true


func earn_medal(event: String, medal: String) -> int:
	var value: int = EVENT_CREDITS.get(medal, 0)
	var previous: int = EVENT_CREDITS.get(profile.medals.get(event, ""), 0)
	if value <= previous:
		return 0
	var reward := value - previous
	profile.medals[event] = medal
	profile.credits += reward
	profile.reputation += reward / 5
	saved = save_to() == OK
	return reward


func save_to(path: String = PATH) -> Error:
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var data := profile.duplicate()
	data["version"] = 1
	file.store_string(JSON.stringify(data))
	var status := file.get_error()
	file.close()
	if status != OK:
		return status
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),
		ProjectSettings.globalize_path(path))
