class_name CoastRoute
extends RefCounted

const GRID := 128.0
const HARBOR_LIMIT := -345.0
const ROAD_HALF := 7.0
const START := Vector3(0, 0.83, 24)
const FLATS := -1760.0
const PINES := -2480.0
const HIGHWAY := -3180.0
const LOOP_SOUTHWEST := Vector2(650, -3330)
const LOOP_NORTHEAST := Vector2(885, -3650)
const LOOP_HEIGHT := 32.0

const EXPANSION := [
	Vector3(526, 136, -1421), Vector3(583, 134, -1530), Vector3(657, 97, -1645),
	Vector3(722, 49, -1760), Vector3(755, 18, -1860), Vector3(755, 14, -1945),
	Vector3(755, 14, -2135), Vector3(755, 14, -2315), Vector3(755, 14, -2430),
	Vector3(736, 20, -2510), Vector3(673, 25, -2585), Vector3(641, 32, -2660),
	Vector3(702, 38, -2750), Vector3(741, 42, -2840), Vector3(693, 50, -2925),
	Vector3(609, 53, -3000), Vector3(591, 46, -3070), Vector3(623, 35, -3155),
	Vector3(650, 32, -3235), Vector3(650, 32, -3330),
]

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
	{"id": "flats", "name": "Salt Flats Workshop", "z": -2010.0, "garage": true, "side": 0.7},
	{"id": "windsock", "name": "Survey Windsock", "z": -2350.0, "garage": false, "side": -0.75},
	{"id": "pine", "name": "Pine Valley Shelter", "z": -2750.0, "garage": true, "side": 0.7},
	{"id": "relay", "name": "Valley Relay", "z": -3010.0, "garage": false, "side": -0.75},
	{"id": "highway", "name": "Old Highway Depot", "z": -3290.0, "garage": true, "side": 0.7},
]

var legacy_end := 0
var points := PackedVector3Array()
var distances := PackedFloat32Array()
var sites: Array[Dictionary] = []


func _init() -> void:
	points = _bake(CONTROLS)
	legacy_end = points.size() - 1
	var extension := _bake(EXPANSION, forward_at(legacy_end))
	points.append_array(extension.slice(1))
	distances.resize(points.size())
	for index in range(1, points.size()):
		distances[index] = distances[index - 1] + points[index - 1].distance_to(points[index])
	for entry: Dictionary in SITES:
		var index := index_at_z(entry["z"])
		var site := entry.duplicate()
		site["index"] = index
		site["position"] = points[index] + right_at(index) * ROAD_HALF * float(entry["side"])
		site["pose"] = Transform3D(
			Basis.looking_at(forward_at(index)), site["position"] + Vector3.UP * 0.85
		)
		sites.append(site)


static func _bake(controls: Array, initial := Vector3.ZERO) -> PackedVector3Array:
	var curve := Curve3D.new()
	curve.bake_interval = 4.0
	for index in range(controls.size()):
		var point: Vector3 = controls[index]
		var before: Vector3 = controls[maxi(0, index - 1)]
		var after: Vector3 = controls[mini(controls.size() - 1, index + 1)]
		var heading := (after - before).normalized()
		if index == 0 and initial != Vector3.ZERO:
			heading = initial
		curve.add_point(point, -heading * before.distance_to(point) * 0.32,
			heading * after.distance_to(point) * 0.32)
	return curve.get_baked_points()


static func district_at(z: float) -> String:
	if z <= HIGHWAY:
		return "Old Highway Loop"
	if z <= PINES:
		return "Pine Valley"
	if z <= FLATS:
		return "Salt Flats"
	return "Switchback Pass" if z < HARBOR_LIMIT else "Harbor City"


func index_at_z(z: float) -> int:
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
	for index in range(legacy_end + 1):
		var point := points[index]
		var distance := location.distance_squared_to(Vector2(point.x, point.z))
		if distance < best:
			best = distance
			elevation = point.y
	return Vector2(sqrt(best), elevation)


static func cell(position: Vector3) -> Vector2i:
	return Vector2i(floori(position.x / GRID), floori(position.z / GRID))


static func cell_id(key: Vector2i) -> String:
	return "%d,%d" % [key.x, key.y]
