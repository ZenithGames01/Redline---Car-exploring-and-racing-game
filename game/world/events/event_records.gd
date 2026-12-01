class_name EventRecords
extends RefCounted

const SAMPLE_INTERVAL := 0.1
const SAMPLE_LIMIT := 1801
const PATH := "user://coast_events.json"

var times: Dictionary = {}
var scores: Dictionary = {}
var replays: Dictionary = {}


func load_from(path: String = PATH) -> void:
	var body: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) \
		if FileAccess.file_exists(path) else null
	if not body is Dictionary or not body.get("times") is Dictionary:
		return
	var version: Variant = body.get("version")
	if version == 1 or version == 2 or version == 3:
		times = body["times"]
		scores = {}
		replays = {}
		if version != 1 and body.get("replays") is Dictionary:
			replays = body["replays"]
		if version == 3 and body.get("scores") is Dictionary:
			scores = body["scores"]


func best(event_id: String, car_id: String) -> float:
	return _best_metric(times, event_id, car_id, 3600.0)


func best_score(event_id: String, car_id: String) -> int:
	return int(_best_metric(scores, event_id, car_id, 100000000.0))


func _best_metric(entries: Dictionary, event_id: String, car_id: String, limit: float) -> float:
	var results: Variant = entries.get(event_id)
	if results is Dictionary:
		var entry: Variant = results.get(car_id)
		if (entry is float or entry is int) and float(entry) > 0.0 and float(entry) < limit:
			return float(entry)
	return 0.0


func register_score(event_id: String, car_id: String, points: int) -> bool:
	if points <= best_score(event_id, car_id) or points >= 100000000:
		return false
	if not scores.get(event_id) is Dictionary:
		scores[event_id] = {}
	scores[event_id][car_id] = points
	return true


func register(event_id: String, car_id: String, seconds: float, frames: Array = []) -> bool:
	var previous := best(event_id, car_id)
	if not is_finite(seconds) or seconds <= 0.0 or seconds >= 3600.0:
		return false
	if previous > 0.0 and seconds >= previous:
		return false
	var car_times: Variant = times.get(event_id)
	if not car_times is Dictionary:
		times[event_id] = {}
	times[event_id][car_id] = seconds
	var key := event_id + ":" + car_id
	if frames.size() >= 2 and frames.size() <= SAMPLE_LIMIT:
		replays[key] = frames
	else:
		replays.erase(key)
	return true


func replay(event_id: String, car_id: String) -> Array[Transform3D]:
	var poses: Array[Transform3D] = []
	var data: Variant = replays.get(event_id + ":" + car_id)
	if not data is Array or data.size() < 2 or data.size() > SAMPLE_LIMIT:
		return poses
	for row: Variant in data:
		if not _valid_frame(row):
			return []
		var position := Vector3(row[0], row[1], row[2])
		var orientation := Quaternion(row[3], row[4], row[5], row[6])
		if not position.is_finite() or not orientation.is_finite():
			return []
		if position.length_squared() > 16000000.0 or orientation.length_squared() < 0.5:
			return []
		poses.append(Transform3D(Basis(orientation.normalized()), position))
	return poses


func _valid_frame(row: Variant) -> bool:
	if not row is Array or row.size() != 7:
		return false
	for value: Variant in row:
		if not (value is float or value is int) or not is_finite(value):
			return false
	return true


static func encode_frame(pose: Transform3D) -> Array:
	var orientation := pose.basis.orthonormalized().get_rotation_quaternion()
	return [
		snappedf(pose.origin.x, 0.01), snappedf(pose.origin.y, 0.01),
		snappedf(pose.origin.z, 0.01), snappedf(orientation.x, 0.0001),
		snappedf(orientation.y, 0.0001), snappedf(orientation.z, 0.0001),
		snappedf(orientation.w, 0.0001),
	]


func save_to(path: String = PATH) -> Error:
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify({"version": 3, "times": times, "scores": scores,
		"replays": replays}))
	var status := file.get_error()
	file.close()
	if status != OK:
		return status
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),
		ProjectSettings.globalize_path(path))
