class_name CoastEvent
extends RefCounted

const COURSES := [
	{"id": "harbor_sprint", "title": "Harbor Sprint", "type": "SPRINT",
		"start": 33.0, "gates": [-32.0, -94.0, -156.0, -221.0, -306.0],
		"targets": [15.0, 19.0, 25.0], "rival": true},
	{"id": "switchback_climb", "title": "Switchback Hill Climb", "type": "TIME ATTACK",
		"start": -502.0, "gates": [-555.0, -645.0, -741.0, -842.0, -935.0,
			-1014.0, -1110.0, -1198.0, -1280.0, -1350.0],
		"targets": [68.0, 81.0, 100.0], "rival": false},
]

var id: String
var title: String
var type: String
var route: CoastRoute
var start: int
var start_pose: Transform3D
var gates := PackedInt32Array()
var targets := PackedFloat32Array()
var has_rival := false


func _init(region: CoastRoute, catalog_index: int) -> void:
	var row: Dictionary = COURSES[catalog_index]
	route = region
	id = row["id"]
	title = row["title"]
	type = row["type"]
	start = route.index_at_z(row["start"])
	start_pose = Transform3D(Basis.looking_at(route.forward_at(start)),
		route.points[start] + route.right_at(start) * 2.05 + Vector3.UP * 0.83)
	for z: float in row["gates"]:
		gates.append(route.index_at_z(z))
	targets = PackedFloat32Array(row["targets"])
	has_rival = row["rival"]


func length_metres() -> float:
	return route.distances[gates[-1]] - route.distances[start]


func medal(seconds: float) -> String:
	for index in range(targets.size()):
		if seconds <= targets[index]:
			return ["Gold", "Silver", "Bronze"][index]
	return "Finished"


func crosses(index: int, from: Vector3, to: Vector3) -> bool:
	var center := route.points[gates[index]]
	var forward := route.forward_at(gates[index])
	var before := (from - center).dot(forward)
	var after := (to - center).dot(forward)
	if before >= 0.0 or after < 0.0:
		return false
	var crossing := from.lerp(to, -before / (after - before)) - center
	return (
		absf(crossing.dot(route.right_at(gates[index]))) <= CoastRoute.ROAD_HALF - 0.25
		and absf(crossing.y) < 3.2
	)


static func time_text(seconds: float) -> String:
	var ms := roundi(maxf(seconds, 0.0) * 1000.0)
	return "%02d:%06.3f" % [floori(ms / 60000.0), float(ms % 60000) / 1000.0]
