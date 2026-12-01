class_name CoastRoute
extends RefCounted

const GRID := 128.0
const HARBOR_LIMIT := -345.0
const ROAD_HALF := 7.0
const START := Vector3(0, 0.83, 24)

const CONTROLS := [
	Vector3(0, 0, 59), Vector3(0, 0, -148), Vector3(0, 0, -317),
	Vector3(3, 1, -425), Vector3(21, 9, -496), Vector3(65, 22, -559),
	Vector3(144, 34, -608), Vector3(225, 43, -646), Vector3(268, 49, -721),
	Vector3(227, 58, -785), Vector3(153, 70, -838), Vector3(165, 75, -923),
	Vector3(250, 88, -973), Vector3(336, 97, -1011), Vector3(345, 103, -1081),
	Vector3(296, 113, -1140), Vector3(314, 122, -1219), Vector3(391, 131, -1286),
	Vector3(473, 135, -1350), Vector3(526, 136, -1421),
]

const SITES := [
	{"id": "harbor", "name": "Harbor Garage", "z": 24.0, "garage": true, "side": 0.66},
	{"id": "wharf", "name": "Breakwater Marker", "z": -194.0, "garage": false, "side": -0.75},
	{"id": "ridge", "name": "Ridge Lay-by", "z": -650.0, "garage": true, "side": 0.7},
	{"id": "switchback", "name": "Old Switchback Marker", "z": -904.0, "garage": false, "side": -0.7},
	{"id": "summit", "name": "Signal Point Garage", "z": -1340.0, "garage": true, "side": 0.65},
]

var points := PackedVector3Array()
var distances := PackedFloat32Array()
var sites: Array[Dictionary] = []


func _init() -> void:
	var curve := Curve3D.new()
	curve.bake_interval = 4.0
	for index in range(CONTROLS.size()):
		var point: Vector3 = CONTROLS[index]
		var before: Vector3 = CONTROLS[maxi(0, index - 1)]
		var after: Vector3 = CONTROLS[mini(CONTROLS.size() - 1, index + 1)]
		var heading := (after - before).normalized()
		curve.add_point(point, -heading * before.distance_to(point) * 0.32,
			heading * after.distance_to(point) * 0.32)
	points = curve.get_baked_points()
	distances.resize(points.size())
	for index in range(1, points.size()):
		distances[index] = distances[index - 1] + points[index - 1].distance_to(points[index])
	for entry: Dictionary in SITES:
		var index := _index_at_z(entry["z"])
		var site := entry.duplicate()
		site["index"] = index
		site["position"] = points[index] + right_at(index) * ROAD_HALF * float(entry["side"])
		site["pose"] = Transform3D(
			Basis.looking_at(forward_at(index)), site["position"] + Vector3.UP * 0.85
		)
		sites.append(site)


func _index_at_z(z: float) -> int:
	for index in range(1, points.size()):
		if points[index].z <= z:
			return index
	return points.size() - 1


func forward_at(index: int) -> Vector3:
	return (points[mini(index + 1, points.size() - 1)] - points[maxi(index - 1, 0)]).normalized()


func right_at(index: int) -> Vector3:
	return forward_at(index).cross(Vector3.UP).normalized()


func nearest_ground(location: Vector2) -> Vector2:
	var best := INF
	var elevation := 0.0
	for point in points:
		var distance := location.distance_squared_to(Vector2(point.x, point.z))
		if distance < best:
			best = distance
			elevation = point.y
	return Vector2(sqrt(best), elevation)


static func cell(position: Vector3) -> Vector2i:
	return Vector2i(floori(position.x / GRID), floori(position.z / GRID))


static func cell_id(key: Vector2i) -> String:
	return "%d,%d" % [key.x, key.y]
