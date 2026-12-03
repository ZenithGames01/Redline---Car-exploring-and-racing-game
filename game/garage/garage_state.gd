extends Node

const SAVE_PATH := "user://garage.json"
const VERSION := 2

var catalog := CarCatalog.new()
var selected_car := "ignition"
var builds: Dictionary = {}
var ready_to_drive := false


func _ready() -> void:
	ready_to_drive = catalog.load_data()
	if not ready_to_drive:
		push_error("REDLINE could not load the car catalog")
		return
	load_profile()


func load_profile(path: String = SAVE_PATH) -> void:
	if not FileAccess.file_exists(path):
		return
	var stored: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not stored is Dictionary:
		return
	var source_builds: Variant = stored.get("builds", {})
	var selected := str(stored.get("selected_car", "ignition"))
	var version: Variant = stored.get("version", 1)
	if version == 1:
		source_builds = {selected: {"installed": stored.get("installed", {}), "tune": {}}}
	elif version != VERSION:
		return
	if source_builds is Dictionary:
		for id: String in catalog.cars:
			if source_builds.get(id) is Dictionary:
				builds[id] = _clean_build(id, source_builds[id])
	if catalog.cars.has(selected):
		selected_car = selected


func save_profile(path: String = SAVE_PATH) -> Error:
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify({
		"version": VERSION, "selected_car": selected_car, "builds": builds,
	}, "\t"))
	var status := file.get_error()
	file.close()
	if status != OK:
		return status
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),
		ProjectSettings.globalize_path(path))


func active_build() -> Dictionary:
	if not builds.has(selected_car):
		builds[selected_car] = {"installed": {}, "tune": {}}
	return builds[selected_car]


func stats() -> Dictionary:
	var build := active_build()
	return catalog.stats_for(selected_car, build["installed"], build["tune"])


func install(slot: String, id: String, reputation := 0) -> String:
	var build := active_build()
	var candidate: Dictionary = build["installed"].duplicate()
	if id.is_empty():
		candidate.erase(slot)
	else:
		var requirement := part_unlock_message(id, reputation)
		if not requirement.is_empty():
			return requirement
		candidate[slot] = id
	var issue := catalog.incompatibility(selected_car, candidate)
	if issue.is_empty():
		build["installed"] = candidate
	return issue


func part_unlock_message(id: String, reputation: int) -> String:
	var minimum := int(catalog.parts.get(id, {}).get("reputation", 0))
	if minimum > reputation:
		return "Earn %d reputation to unlock (%d earned)." % [minimum, reputation]
	return ""


func _clean_build(id: String, stored: Dictionary) -> Dictionary:
	var installed := {}
	var saved_parts: Variant = stored.get("installed", {})
	if saved_parts is Dictionary:
		for slot: String in catalog.slots:
			var part_id := str(saved_parts.get(slot, ""))
			if catalog.fits(id, part_id) and catalog.parts[part_id]["slot"] == slot:
				installed[slot] = part_id
	var changed := true
	while changed:
		changed = false
		for slot: String in installed.keys():
			for requirement: String in catalog.parts[installed[slot]]["requires"]:
				if requirement not in installed.values():
					installed.erase(slot)
					changed = true
					break
	var tune := {}
	var saved_tune: Variant = stored.get("tune", {})
	if saved_tune is Dictionary:
		for key: String in CarCatalog.TUNE_FIELDS:
			if saved_tune.has(key):
				tune[key] = catalog.tune_value(saved_tune, key)
	return {"installed": installed, "tune": tune}
