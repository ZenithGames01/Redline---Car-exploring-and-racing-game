class_name CarCatalog
extends RefCounted

const PATH := "res://data/catalog.json"
const CAR_IDS := ["ignition", "finch", "rook", "vesper", "lark", "strata", "kite"]
const STAT_FIELDS := [
	"mass", "torque_scale", "rpm_limit", "grip", "brake_force", "brake_bias", "aero_drag",
	"aero_downforce", "spring_rate", "bump_damping", "rebound_damping", "anti_roll_rate",
	"ride_height", "camber", "toe", "final_drive", "gear_scale", "diff_stiffness",
	"rough_grip", "loose_grip", "wheel_inertia",
]

const TUNE_FIELDS := {
	"Tire pressure": [26.0, 40.0, 32.0, 0.5],
	"Gear ratio scale": [0.85, 1.15, 1.0, 0.01],
	"Camber": [-3.5, 0.0, -1.43, 0.1],
	"Toe": [-0.5, 0.5, -0.23, 0.01],
	"Anti-roll bars": [0.65, 1.40, 1.0, 0.01],
	"Spring rate": [0.75, 1.30, 1.0, 0.01],
	"Ride height": [-0.04, 0.04, 0.0, 0.005],
	"Damping": [0.75, 1.30, 1.0, 0.01],
	"Aero balance": [-0.15, 0.15, 0.0, 0.01],
	"Brake bias": [-0.08, 0.08, 0.0, 0.01],
	"Differential lock": [0.40, 1.80, 1.0, 0.05],
}

var cars: Dictionary[String, Dictionary] = {}
var parts: Dictionary[String, Dictionary] = {}
var slots: Array[String] = []


func load_data() -> bool:
	var payload: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not payload is Dictionary or payload.get("version") != 1:
		return false
	cars.clear()
	parts.clear()
	slots.clear()
	var car_rows: Variant = payload.get("cars")
	var part_rows: Variant = payload.get("parts")
	if not car_rows is Array or not part_rows is Array:
		return false
	for item: Variant in car_rows:
		if not _valid_car(item) or cars.has(item["id"]):
			return false
		cars[item["id"]] = item
	for item: Variant in part_rows:
		if not _valid_part(item) or parts.has(item["id"]):
			return false
		parts[item["id"]] = item
		if item["slot"] not in slots:
			slots.append(item["slot"])
	return validation_errors().is_empty()


func _valid_car(row: Variant) -> bool:
	return (
		_basic_entry(row) and Color.html_is_valid(str(row.get("paint", "")))
		and row.get("bio") is String and row.get("tags") is Array and row.get("type") is String
	)


func _valid_part(row: Variant) -> bool:
	return (
		_basic_entry(row) and row.get("slot") is String and row.get("requires") is Array
		and row.get("tags") is Array and _number(row.get("price"))
		and row.get("tier") is String and row.get("visual") is String
	)


func _basic_entry(row: Variant) -> bool:
	return (
		row is Dictionary and row.get("id") is String and not row["id"].is_empty()
		and row.get("name") is String and row.get("stats") is Dictionary
	)


func validation_errors() -> PackedStringArray:
	var errors := PackedStringArray()
	for id in CAR_IDS:
		if not cars.has(id):
			errors.append("Missing car " + id)
			continue
		var car := cars[id]
		for key: String in STAT_FIELDS:
			if not _number(car["stats"].get(key)):
				errors.append("%s has invalid %s" % [id, key])
		if car.get("layout") not in ["rear", "front", "all"]:
			errors.append("Invalid drivetrain on " + id)
		if car.get("induction") not in ["natural", "turbo", "supercharger"]:
			errors.append("Invalid induction on " + id)

	for id in parts:
		var part := parts[id]
		if part.get("induction") not in ["", "natural", "turbo", "supercharger"]:
			errors.append("Invalid induction on " + id)
		for stat: String in part["stats"]:
			if stat not in STAT_FIELDS or not _number(part["stats"][stat]):
				errors.append("%s has invalid modifier %s" % [id, stat])
		for requirement: String in part["requires"]:
			if not parts.has(requirement):
				errors.append("%s requires unknown part %s" % [id, requirement])
			elif parts[requirement]["slot"] == part["slot"]:
				errors.append("%s requires a part from its own slot" % id)
		var fits_any := false
		for car_id in cars:
			fits_any = fits_any or fits(car_id, id)
		if not fits_any:
			errors.append("No car fits " + id)
	return errors


func fits(car_id: String, part_id: String) -> bool:
	if not cars.has(car_id) or not parts.has(part_id):
		return false
	var tags: Array = parts[part_id]["tags"]
	return tags.is_empty() or tags.any(func(tag: String) -> bool: return tag in cars[car_id]["tags"])


func incompatibility(car_id: String, installed: Dictionary) -> String:
	for slot: String in installed:
		var id := str(installed[slot])
		if not fits(car_id, id) or parts[id]["slot"] != slot:
			return "%s does not fit this car." % part_name(id)
		for requirement: String in parts[id]["requires"]:
			if requirement not in installed.values():
				return "%s requires %s." % [part_name(id), part_name(requirement)]
	return ""


func part_name(id: String) -> String:
	return parts.get(id, {}).get("name", id)


func stats_for(car_id: String, installed: Dictionary = {}, tune: Dictionary = {}) -> Dictionary:
	var car := cars[car_id]
	var stats: Dictionary = car["stats"].duplicate()
	stats["car_id"] = car_id
	stats["layout"] = car["layout"]
	stats["induction"] = car["induction"]
	stats["paint"] = car["paint"]
	var appearance := {}
	for id: String in installed.values():
		var part := parts[id]
		for key: String in part["stats"]:
			stats[key] += part["stats"][key]
		if not str(part["induction"]).is_empty():
			stats["induction"] = part["induction"]
		if not str(part["visual"]).is_empty():
			appearance[part["slot"]] = part["visual"]
	stats["appearance"] = appearance
	_apply_tune(stats, tune)
	return stats


func _apply_tune(stats: Dictionary, tune: Dictionary) -> void:
	stats["grip"] *= 1.0 - absf(tune_value(tune, "Tire pressure") - 32.0) * 0.008
	stats["gear_scale"] *= tune_value(tune, "Gear ratio scale")
	stats["camber"] += deg_to_rad(tune_value(tune, "Camber") + 1.43)
	stats["toe"] += deg_to_rad(tune_value(tune, "Toe") + 0.23)
	stats["anti_roll_rate"] *= tune_value(tune, "Anti-roll bars")
	stats["spring_rate"] *= tune_value(tune, "Spring rate")
	stats["ride_height"] += tune_value(tune, "Ride height")
	stats["bump_damping"] *= tune_value(tune, "Damping")
	stats["rebound_damping"] *= tune_value(tune, "Damping")
	stats["aero_balance"] = tune_value(tune, "Aero balance")
	stats["brake_bias"] += tune_value(tune, "Brake bias")
	stats["diff_stiffness"] *= tune_value(tune, "Differential lock")


func tune_value(tune: Dictionary, key: String) -> float:
	var range_values: Array = TUNE_FIELDS[key]
	var value: Variant = tune.get(key, range_values[2])
	if not _number(value):
		return range_values[2]
	return clampf(value, range_values[0], range_values[1])


func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


static func performance_index(stats: Dictionary, power_kw: float) -> int:
	var kw_per_tonne := power_kw / float(stats["mass"]) * 1000.0
	var grip := float(stats["grip"])
	var braking := float(stats["brake_force"]) / float(stats["mass"])
	var aero := float(stats["aero_downforce"]) * 40.0 - float(stats["aero_drag"]) * 26.0
	var score := 105.0 + kw_per_tonne * 1.42 + grip * 117.0 + braking * 34.0 + aero
	return clampi(roundi(score), 100, 999)


static func performance_class(index: int) -> String:
	var bands := ["D", "C", "B", "A", "S", "X"]
	return bands[clampi(floori((index - 100) / 150.0), 0, 5)]
