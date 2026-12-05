extends RefCounted

const HALF := 1300.0
const SEA := 2.12
const LAND_FINISH := preload("res://world/coast/city_ground.gdshader")
const WATER_FINISH := preload("res://world/coast/city_water.gdshader")

var center := Vector2.ZERO
var turn := 1.0
var _count := 0
var _step := 0.0
var _samples := PackedFloat32Array()
var _land_material := ShaderMaterial.new()
var _water_material := ShaderMaterial.new()


func build(parent: Node3D, data: Dictionary, origin: Vector2, heading: float,
		district: int) -> void:
	center = origin
	turn = heading
	_count = data.grid_size
	_step = 2.0 * HALF / (_count - 1)
	_samples = PackedFloat32Array(data.terrain)
	if district == 1 and data.has("terrain_colors"):
		_smooth_urban_grade()
	for iz in _count:
		for ix in _count:
			var offset := iz * _count + ix
			var edge := mini(mini(ix, iz), mini(_count - ix - 1, _count - iz - 1)) * _step
			var elevation := _samples[offset]
			var shore := 2.8 + minf(elevation, 0.0) * 0.48
			_samples[offset] = shore + maxf(0.0, elevation) * 0.42 * smoothstep(0.0, 235.0, edge)
	var land := Node3D.new()
	land.name = "Terrain_%d" % district
	parent.add_child(land)
	_land_material.shader = LAND_FINISH
	_water_material.shader = WATER_FINISH
	var colors := _surface_colors(data, district)
	for z in range(0, _count - 1, 16):
		for x in range(0, _count - 1, 16):
			_piece(land, x, z, colors)
	_water(land, data.water_mesh)


# The source elevation raster includes rooftops. Remove block-scale spikes from the
# roadbed while retaining the larger hills and the original sea-floor contour.
func _smooth_urban_grade() -> void:
	var levels := _samples.duplicate()
	for z in range(2, _count - 2):
		for x in range(2, _count - 2):
			var index := z * _count + x
			if _samples[index] < 0.0:
				continue
			var neighborhood := PackedFloat32Array()
			for dz in range(-2, 3):
				for dx in range(-2, 3):
					neighborhood.append(_samples[index + dz * _count + dx])
			neighborhood.sort()
			levels[index] = minf(_samples[index], neighborhood[6] + 2.0)
	# Two separable 5-tap binomial passes avoid directional ridges between blocks.
	for stride: int in [1, _count]:
		var filtered := levels.duplicate()
		for z in range(2, _count - 2):
			for x in range(2, _count - 2):
				var i := z * _count + x
				if levels[i] >= 0.0:
					var sum := levels[i - 2 * stride] + levels[i + 2 * stride]
					sum += (levels[i - stride] + levels[i + stride]) * 4.0
					filtered[i] = (sum + levels[i] * 6.0) / 16.0
		levels = filtered
	_samples = levels


func _surface_colors(data: Dictionary, district: int) -> PackedColorArray:
	var survey := PackedByteArray(data.get("terrain_colors", []))
	var lots := PackedInt32Array()
	lots.resize(_samples.size())
	for b: Array in data.buildings:
		var shape: Array = b[0]
		if shape.size() < 6:
			continue
		var min_corner := Vector2(shape[0], shape[1])
		var max_corner := min_corner
		for i in range(2, shape.size(), 2):
			var p := Vector2(shape[i], shape[i + 1])
			min_corner = min_corner.min(p)
			max_corner = max_corner.max(p)
		var a := Vector2i(((min_corner + Vector2.ONE * (HALF - 12.0)) / _step).floor())
		var bnd := Vector2i(((max_corner + Vector2.ONE * (HALF + 12.0)) / _step).ceil())
		for z in range(maxi(0, a.y), mini(_count, bnd.y + 1)):
			for x in range(maxi(0, a.x), mini(_count, bnd.x + 1)):
				lots[z * _count + x] += 1
	var colors := PackedColorArray()
	colors.resize(_samples.size())
	for i in colors.size():
		var hue := Color(0.15, 0.205 + district * 0.009, 0.105)
		if not survey.is_empty():
			hue = Color(survey[3 * i] / 255.0, survey[3 * i + 1] / 255.0, survey[3 * i + 2] / 255.0)
			hue = hue.lerp(Color(0.19, 0.23, 0.16), 0.26)
		if lots[i] > 0:
			hue = hue.lerp(Color(0.38, 0.37, 0.33), minf(0.9, 0.61 + lots[i] * 0.07))
		colors[i] = hue
	return colors


func to_world_xz(local: Vector2) -> Vector2:
	return center + turn * local


func to_local_xz(at: Vector2) -> Vector2:
	return turn * (at - center)


# The same diagonal as the terrain mesh prevents hovering roads on convex slopes.
func height_local(local: Vector2) -> float:
	var uv := ((local + Vector2.ONE * HALF) / _step).clamp(Vector2.ZERO, Vector2.ONE * (_count - 1))
	var x := mini(floori(uv.x), _count - 2)
	var z := mini(floori(uv.y), _count - 2)
	var u := uv.x - x
	var v := uv.y - z
	var i := z * _count + x
	var b := _samples[i + 1]
	var c := _samples[i + _count]
	if u + v <= 1.0:
		return _samples[i] * (1.0 - u - v) + b * u + c * v
	return _samples[i + _count + 1] * (u + v - 1.0) + (1.0 - v) * b + (1.0 - u) * c


func street_point(source: Vector3) -> Vector3:
	var p := Vector2(source.x, source.z)
	var at := to_world_xz(p)
	return Vector3(at.x, height_local(p) + 0.15, at.y)


func _piece(land: Node3D, first_x: int, first_z: int, colors: PackedColorArray) -> void:
	var points := PackedVector3Array()
	var tints := PackedColorArray()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var width := mini(17, _count - first_x)
	var depth := mini(17, _count - first_z)
	for z in depth:
		var iz := first_z + z
		for x in width:
			var ix := first_x + x
			var i := iz * _count + ix
			var at := to_world_xz(Vector2(ix, iz) * _step - Vector2.ONE * HALF)
			points.append(Vector3(at.x, _samples[i], at.y))
			tints.append(colors[i])
			var dx := _samples[iz * _count + maxi(ix - 1, 0)]
			dx -= _samples[iz * _count + mini(ix + 1, _count - 1)]
			var dz := _samples[maxi(iz - 1, 0) * _count + ix]
			dz -= _samples[mini(iz + 1, _count - 1) * _count + ix]
			normals.append(Vector3(dx * turn, 2.0 * _step, dz * turn).normalized())
			if x + 1 < width and z + 1 < depth:
				var k := z * width + x
				indices.append_array(PackedInt32Array([k, k + 1, k + width,
					k + width, k + 1, k + width + 1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = tints
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _land_material)
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	land.add_child(visual)
	var body := StaticBody3D.new()
	body.set_meta("surface", "grass")
	var collider := CollisionShape3D.new()
	collider.shape = mesh.create_trimesh_shape()
	body.add_child(collider)
	land.add_child(body)


func _water(land: Node3D, source: Dictionary) -> void:
	var sea := MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(2720, 2720)
	sea.mesh = sheet
	sea.position = Vector3(center.x, SEA, center.y)
	sea.material_override = _water_material
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	land.add_child(sea)
	var vertices := PackedFloat32Array(source.get("vertices", []))
	var indices := PackedInt32Array(source.get("indices", []))
	if vertices.is_empty() or indices.is_empty():
		return
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in range(0, vertices.size(), 3):
		var local := Vector2(vertices[i], vertices[i + 2])
		var world := to_world_xz(local)
		points.append(Vector3(world.x, height_local(local) + 0.075, world.y))
		normals.append(Vector3.UP)
	for i in range(0, indices.size(), 3):
		var first := indices[i]
		indices[i] = indices[i + 2]
		indices[i + 2] = first
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var stream := MeshInstance3D.new()
	stream.mesh = mesh
	stream.material_override = _water_material
	stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	land.add_child(stream)
