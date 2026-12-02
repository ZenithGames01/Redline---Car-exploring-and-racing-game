class_name CoastEvent
extends RefCounted

const COURSES := [
	{"id": "harbor_sprint", "title": "Harbor Sprint", "type": "SPRINT",
		"start": 33.0, "gates": [-32.0, -94.0, -156.0, -221.0, -306.0],
		"targets": [15.0, 19.0, 25.0], "rival": 14.7},
	{"id": "switchback_climb", "title": "Switchback Hill Climb", "type": "TIME ATTACK",
		"start": -502.0, "gates": [-555.0, -645.0, -741.0, -842.0, -935.0,
			-1014.0, -1110.0, -1198.0, -1280.0, -1350.0],
		"targets": [68.0, 81.0, 100.0]},
	{"id": "dock_dash", "title": "Dock Dash", "type": "SPRINT",
		"line": [Vector2(-96, 31), Vector2(-96, -296)],
		"targets": [15.0, 19.0, 25.0], "rival": 15.1},
	{"id": "tunnel_dash", "title": "Tunnel Dash", "type": "SPRINT",
		"start": -268.0, "gates": [-325.0, -379.0, -427.0, -494.0],
		"targets": [14.0, 18.0, 24.0], "rival": 14.5},
	{"id": "quay_loop", "title": "Quay Loop", "type": "CIRCUIT",
		"loop": [Vector2(0, -48), Vector2(96, -146)], "laps": 2,
		"targets": [55.0, 68.0, 86.0], "rival": 58.0},
	{"id": "dock_loop", "title": "Dock Loop", "type": "CIRCUIT",
		"loop": [Vector2(-96, -146), Vector2(0, -244)], "laps": 2,
		"targets": [55.0, 68.0, 86.0], "rival": 59.0},
	{"id": "harbor_loop", "title": "Harbor Grand Loop", "type": "CIRCUIT",
		"loop": [Vector2(-96, 50), Vector2(96, -244)], "laps": 2,
		"targets": [96.0, 120.0, 153.0], "rival": 105.0},
	{"id": "ridge_drift", "title": "Ridge Drift", "type": "DRIFT",
		"start": -622.0, "gates": [-675.0, -726.0, -776.0, -829.0, -884.0],
		"targets": [2600.0, 1650.0, 850.0]},
	{"id": "signal_drift", "title": "Signal Drift", "type": "DRIFT",
		"start": -984.0, "gates": [-1035.0, -1090.0, -1150.0, -1205.0, -1260.0],
		"targets": [2850.0, 1850.0, 950.0]},
	{"id": "switchback_descent", "title": "Switchback Descent", "type": "TIME ATTACK",
		"start": -1328.0, "gates": [-1285.0, -1205.0, -1120.0, -1036.0, -939.0,
			-852.0, -769.0, -683.0, -596.0, -516.0],
		"targets": [67.0, 80.0, 98.0], "reverse": true},
	{"id": "salt_speed", "title": "Survey Speed Trap", "type": "SPEED TRAP", "metric": "speed",
		"start": -1966.0, "gates": [-2175.0, -2370.0], "targets": [200.0, 155.0, 110.0]},
	{"id": "salt_drag", "title": "Salt Line", "type": "DRAG",
		"start": -1980.0, "gates": [-2181.0, -2382.0],
		"targets": [13.0, 16.0, 21.0], "rival": 16.0},
	{"id": "pine_delivery", "title": "Relay Delivery", "type": "DELIVERY",
		"metric": "cargo", "weather": 2, "start": -2500.0,
		"gates": [-2605.0, -2705.0, -2800.0, -2865.0], "targets": [98.0, 90.0, 75.0]},
	{"id": "pine_rally", "title": "Pine Valley Rally", "type": "RALLY",
		"start": -2500.0, "gates": [-2580.0, -2660.0, -2735.0, -2830.0, -2915.0, -3000.0, -3090.0],
		"targets": [41.0, 53.0, 67.0], "weather": 2},
	{"id": "highway_loop", "title": "Old Highway Endurance", "type": "CIRCUIT",
		"loop": [CoastRoute.LOOP_SOUTHWEST, CoastRoute.LOOP_NORTHEAST],
		"elevation": CoastRoute.LOOP_HEIGHT, "laps": 3,
		"targets": [148.0, 195.0, 232.0], "rival": 173.0},
	{"id": "harbor_slalom", "title": "Quay Slalom", "type": "PRECISION",
		"line": [Vector2(96, 22), Vector2(96, -156)], "slalom": true,
		"targets": [22.0, 29.0, 39.0]},
	{"id": "dock_parking", "title": "Dockside Parking", "type": "PRECISION", "metric": "parking",
		"line": [Vector2(-96, 17), Vector2(-96, -71)], "targets": [95.0, 87.0, 72.0]},
	{"id": "salt_economy", "title": "Salt Flats Eco Run", "type": "EFFICIENCY", "metric": "economy",
		"start": -1945.0, "gates": [-2080.0, -2210.0, -2375.0], "targets": [88.0, 75.0, 60.0]},
]

const PARKING_SIZE := Vector2(3.4, 7.0)
const ECO_LIMIT := 65.0
const ECO_BUDGET := 43.0

var id: String
var title: String
var type: String
var points := PackedVector3Array()
var distances := PackedFloat32Array()
var start: int
var start_pose: Transform3D
var gates := PackedInt32Array()
var gate_offsets := PackedFloat32Array()
var slalom := false
var turns := PackedInt32Array()
var targets := PackedFloat32Array()
var laps := 1
var rival_seconds := 0.0
var has_rival := false
var is_drift := false
var metric := ""
var weather := 1
var elevation := -0.013
var half_width := CoastRoute.ROAD_HALF - 0.25


func _init(region: CoastRoute, catalog_index: int) -> void:
	var row: Dictionary = COURSES[catalog_index]
	id = row["id"]
	title = row["title"]
	type = row["type"]
	laps = row.get("laps", 1)
	rival_seconds = row.get("rival", 0.0)
	has_rival = rival_seconds > 0.0
	is_drift = type == "DRIFT"
	metric = row.get("metric", "")
	slalom = row.get("slalom", false)
	weather = row.get("weather", 1)
	elevation = row.get("elevation", -0.013)
	targets = PackedFloat32Array(row["targets"])
	if row.has("loop"):
		_build_loop(row["loop"][0], row["loop"][1])
	elif row.has("line"):
		_build_line(row["line"][0], row["line"][1])
	else:
		_build_region(region, row)

	gate_offsets.resize(gates.size())
	if slalom:
		half_width = 1.95
		for index in range(gate_offsets.size()):
			gate_offsets[index] = 2.1 if index % 2 == 0 else -2.1

	var grip_side := 2.05 if has_rival else 0.0
	start_pose = Transform3D(Basis.looking_at(forward_at(start)),
		points[start] + right_at(start) * grip_side + Vector3.UP * 0.83)


func _build_region(region: CoastRoute, row: Dictionary) -> void:
	points = region.points
	var reversed: bool = row.get("reverse", false)
	if reversed:
		points = points.duplicate()
		points.reverse()
	start = _route_index(region, row["start"], reversed)
	for z: float in row["gates"]:
		gates.append(_route_index(region, z, reversed))
	_measure()


func _route_index(region: CoastRoute, z: float, reversed: bool) -> int:
	var index := region.index_at_z(z)
	return points.size() - 1 - index if reversed else index


func _build_line(a: Vector2, b: Vector2) -> void:
	half_width = 5.65
	_line(a, b)
	_measure()
	var count := 8 if slalom else 4
	if metric == "parking":
		gates.append(roundi((points.size() - 1) * 0.30))
		gates.append(roundi((points.size() - 1) * 0.71))
	else:
		for step in range(1, count + 1):
			gates.append(roundi(step * (points.size() - 1) / float(count)))


func _build_loop(corner: Vector2, opposite: Vector2) -> void:
	half_width = 5.6
	var center := Vector2((corner.x + opposite.x) * 0.5, corner.y)
	var northwest := Vector2(corner.x, opposite.y)
	var northeast := opposite
	var southeast := Vector2(opposite.x, corner.y)
	_line(center, corner + Vector2(6, 0))
	start = 0
	gates.append((points.size() - 1) >> 1)
	_bend(corner, Vector2.LEFT, Vector2.UP)
	_gated_straight(northwest + Vector2(0, 6))
	_bend(northwest, Vector2.UP, Vector2.RIGHT)
	_gated_straight(northeast + Vector2(-6, 0))
	_bend(northeast, Vector2.RIGHT, Vector2.DOWN)
	_gated_straight(southeast + Vector2(0, -6))
	_bend(southeast, Vector2.DOWN, Vector2.LEFT)
	_line(_flat(points[-1]), center)
	gates.append(points.size() - 1)
	_measure()


func _gated_straight(end: Vector2) -> void:
	var first := points.size() - 1
	_line(_flat(points[first]), end)
	gates.append((first + points.size() - 1) >> 1)


func _line(a: Vector2, b: Vector2) -> void:
	var steps := maxi(1, ceili(a.distance_to(b) / 2.5))
	for index in range(steps + 1):
		if index == 0 and not points.is_empty():
			continue
		_append(a.lerp(b, float(index) / steps))


func _bend(corner: Vector2, inbound: Vector2, outbound: Vector2) -> void:
	turns.append(points.size() - 1)
	var center := corner - inbound * 6 + outbound * 6
	var spoke := -outbound * 6
	for step in range(1, 13):
		_append(center + spoke.rotated(PI * 0.5 * step / 12.0))


func _append(at: Vector2) -> void:
	points.append(Vector3(at.x, elevation, at.y))


func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


func _measure() -> void:
	distances.resize(points.size())
	for index in range(1, points.size()):
		distances[index] = distances[index - 1] + points[index - 1].distance_to(points[index])


func forward_at(index: int) -> Vector3:
	return (points[mini(index + 1, points.size() - 1)] - points[maxi(index - 1, 0)]).normalized()


func right_at(index: int) -> Vector3:
	return forward_at(index).cross(Vector3.UP).normalized()


func lap_metres() -> float:
	return distances[finish_point()] - distances[start]


func length_metres() -> float:
	return lap_metres() * laps


func medal(result: float) -> String:
	var higher := is_drift or not metric.is_empty()
	for index in range(targets.size()):
		if (higher and result >= targets[index]) or (not higher and result <= targets[index]):
			return ["Gold", "Silver", "Bronze"][index]
	return "Finished"


func metric_text(value: float) -> String:
	match metric:
		"speed":
			return "%d km/h" % roundi(value)
		"cargo":
			return "%d%% intact" % roundi(value)
		"parking", "economy":
			return "%d / 100" % roundi(value)
	return "%d pts" % roundi(value) if is_drift else time_text(value)


func gate_center(index: int) -> Vector3:
	return points[gates[index]] + right_at(gates[index]) * gate_offsets[index]


func finish_point() -> int:
	return points.size() - 1 if metric == "parking" else gates[-1]


func parking_pose() -> Transform3D:
	var last := finish_point()
	return Transform3D(Basis.looking_at(forward_at(last)),
		points[last] + right_at(last) * 1.8)


func crosses(index: int, from: Vector3, to: Vector3) -> bool:
	var center := gate_center(index)
	var forward := forward_at(gates[index]).slide(Vector3.UP).normalized()
	var before := (from - center).dot(forward)
	var after := (to - center).dot(forward)
	if before >= 0.0 or after < 0.0:
		return false
	var crossing := from.lerp(to, -before / (after - before)) - center
	return absf(crossing.dot(right_at(gates[index]))) <= half_width and absf(crossing.y) < 3.2


func nearest_segment(index: int, at: Vector3) -> int:
	var first := start if index == 0 else gates[index - 1]
	var best := first
	var best_distance := INF
	for segment in range(first, gates[index]):
		var point := Geometry3D.get_closest_point_to_segment(at, points[segment], points[segment + 1])
		var distance := at.distance_squared_to(point)
		if distance < best_distance:
			best_distance = distance
			best = segment
	return best


static func time_text(seconds: float) -> String:
	var ms := roundi(maxf(seconds, 0.0) * 1000.0)
	return "%02d:%06.3f" % [floori(ms / 60000.0), float(ms % 60000) / 1000.0]
