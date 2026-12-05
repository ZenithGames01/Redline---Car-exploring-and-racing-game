extends Node3D

const CITY_LAYOUT := preload("res://world/coast/city_layout.gd")
const SCENERY := preload("res://world/coast/low_poly_scenery.gd")
const ARCHITECTURE := preload("res://world/coast/harbor_architecture.gd")
const INLAND := preload("res://world/coast/inland_land.gd")
const GANTRY := preload("res://assets/coast/cargo_gantry.glb")
const LAMP := preload("res://assets/coast/street_lamp.glb")

const WATER := Color("#31677b")
const HIGH_GROUND := Color("#536559")
const CITY := Color("#5b6470")
const SIDES := [-1, 1]
const BLOCK_CENTERS := [1.0, -97.0, -195.0, -291.0]

var city := CITY_LAYOUT.new()
var route: CoastRoute
var kit := CoastKit.new()
var scenery := SCENERY.new()
var architecture := ARCHITECTURE.new()
var _water: StandardMaterial3D
var _grove: Array[String] = []
var _next_house := 1
var _next_parked_car := 4
var _noise := FastNoiseLite.new()
var _details: Dictionary[Vector2i, Node3D] = {}
var _origin := Vector2i(65536, 65536)
var _pending_details: Array[Vector2i] = []
var _detail_range := 2
var _tree: CylinderMesh
var _lamps: Array[OmniLight3D] = []


func build(region: CoastRoute) -> void:
	route = region
	scenery.load_pack()
	for id in scenery.meshes.keys():
		if id.begins_with("grove_"):
			_grove.append(id)
	_grove.sort()
	_noise.seed = 893111
	_noise.frequency = 0.009
	_build_water()
	_build_city()
	_build_highlands()
	_build_vegetation()
	var roads := CoastRoads.new()
	roads.route = route
	roads.kit = kit
	roads.build(self)
	_build_tunnel()
	INLAND.new().build(self, route, kit)
	_build_sites()
	city.build(self, route)
	_batch_details()
	set_process(false)
	Preferences.changed.connect(_apply_style)
	_apply_style()


func _apply_style() -> void:
	city.apply_style()
	var low_poly: bool = Preferences.values.world_style == 1
	scenery.set_enabled(low_poly)
	architecture.show_style(Preferences.values.world_style == 2, low_poly)
	_water.albedo_color = Color("#4083a5") if low_poly else WATER
	kit.material(INLAND.FOREST).albedo_color = Color("#4f765d") if low_poly \
		else INLAND.FOREST
	kit.material(INLAND.SALT).albedo_color = Color("#dec3a9") if low_poly \
		else INLAND.SALT


func _build_water() -> void:
	var waterfront := kit.solid(
		self, Vector3(242, 6, 467), Vector3(0, -3.19, -152), CITY
	)
	waterfront.set_meta("surface", "concrete")
	var water := kit.block(
		self, Vector3(2300, 0.05, 2700), Vector3(-500, -5.5, -702), WATER
	)
	_water = StandardMaterial3D.new()
	_water.albedo_color = WATER
	_water.roughness = 0.31
	_water.metallic = 0.43
	water.material_override = _water
	kit.solid(self, Vector3(1, 0.92, 439), Vector3(-119, 0.27, -155), Color("#9ba8ac"))


func _build_city() -> void:
	for row in range(BLOCK_CENTERS.size()):
		var z := float(BLOCK_CENTERS[row])
		for side in SIDES:
			var block := kit.solid(
				self, Vector3(74, 0.35, 71), Vector3(side * 49, -0.015, z), Color("#87919a")
			)
			block.set_meta("surface", "concrete")
			for index in range(3):
				_build_lot(side, row, index, z)
		_warehouses(z, row)
		_city_props(z)
	_build_docks()


func _build_lot(side: int, row: int, index: int, z: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 512 + row * 51 + (side + 1) * 300 + index * 19
	var height := rng.randf_range(7.0, 38.0)
	var mark := "harbor_tower" if (index + row) % 2 == 0 else "quay_tower"
	var low_poly_height := height
	if (index > 0 or row >= 2) and scenery.meshes.has("house_%d" % _next_house):
		mark = "house_%d" % _next_house
		_next_house += 1
		low_poly_height = clampf(height * 0.53, 7.5, 14.0)
	var center := Vector3(side * (26 + index * 22), height * 0.5, z - 7)
	var width := 17.0
	var depth := rng.randf_range(22.0, 37.0)
	var colors := [Color("#3e4e62"), Color("#685853"), Color("#6c7e87"), Color("#777476")]
	var paint: Color = colors[rng.randi_range(0, colors.size() - 1)]
	var bounds := Vector3(width, height, depth)
	var building := kit.solid(self, bounds, center, paint)
	var classic_facade := Node3D.new()
	_detail_cell(center).add_child(classic_facade)
	kit.block(classic_facade, Vector3(width + 0.34, 0.35, depth + 0.45),
		center + Vector3.UP * height * 0.5, paint.lightened(0.24))
	var house_yaw := PI if mark.begins_with("house_") and side > 0 else 0.0
	var styled_bounds := Vector3(width, low_poly_height, depth)
	var alternate := scenery.place(building, mark, Vector3.DOWN * height * 0.5,
		styled_bounds, house_yaw, building.get_child(0))
	if alternate != null:
		scenery.track(classic_facade, false)
	architecture.build_lot(self, classic_facade, kit, center, bounds, paint, alternate != null)
	var detail := classic_facade
	for floor_index in range(1, floori(height / 4.0)):
		var dark := Color("#2a3544").lerp(Color("#eeb677"), rng.randf_range(0.0, 0.48))
		for facing in SIDES:
			var strip := Vector3(12, 1.12, 0.12)
			var at := Vector3(center.x, floor_index * 4.0, center.z + facing * (depth * 0.5 + 0.02))
			kit.block(detail, strip, at, dark)
			var flank: float = center.x + facing * (width * 0.5 + 0.02)
			kit.block(detail, Vector3(0.12, 1.12, depth * 0.75),
				Vector3(flank, floor_index * 4.0, center.z), dark)
	var awning := Color("#9a4738") if side > 0 else Color("#21484f")
	kit.block(detail, Vector3(12, 0.3, 2.0), Vector3(center.x, 3.1, center.z + depth * 0.5), awning)


func _warehouses(z: float, row: int) -> void:
	var paint := Color("#475f65")
	var building := kit.solid(self, Vector3(14, 6, 40), Vector3(112, 3, z), paint)
	var props := Node3D.new()
	_detail_cell(Vector3(106, 0, z)).add_child(props)
	kit.block(props, Vector3(15, 0.2, 41), Vector3(112, 6.12, z), paint.lightened(0.38))
	var kind := "warehouse" if row % 2 == 0 else "market"
	if scenery.place(building, kind, Vector3.DOWN * 3.0, Vector3(40, 6, 14),
			PI * 0.5, building.get_child(0)):
		scenery.track(props, false)
	for index in range(4):
		var at := Vector3(105, 1.55, z - 13.0 + index * 8.2)
		kit.block(props, Vector3(0.2, 2.9, 4.5), at, Color("#242f39"))
	var lamp_point := Vector3(9 if row % 2 == 0 else -9, 0, z + 35.0)
	_lamp(_detail_cell(lamp_point), lamp_point)


func _city_props(z: float) -> void:
	for side: int in SIDES:
		var heading := PI * 0.5 * side
		var at := Vector3(side * 12.1, 0.16, z + 22.5)
		var props := _detail_cell(at)
		scenery.place(props, "bench", at, Vector3(2.2, 0.84, 0.72), heading)
		var fence := at + Vector3(0, 0, -8.6)
		scenery.place(props, "fence", fence, Vector3(5.0, 1.1, 0.2), heading)
		for shift in [-3.7, 3.7]:
			var parked := Vector3(side * 82.0, 0.162, z + 20.0 + shift)
			scenery.place(_detail_cell(parked), "street_%d" % _next_parked_car,
				parked, Vector3(1.96, 1.53, 4.5), 0.0 if side > 0 else PI)
			_next_parked_car = 4 + posmod(_next_parked_car - 3, 10)


func _build_docks() -> void:
	for berth in range(3):
		var z := -51.0 - berth * 98.0
		var quay := kit.solid(
			self, Vector3(28, 0.65, 37), Vector3(-132, -0.516, z), Color("#6e7780")
		)
		quay.set_meta("surface", "concrete")
		var ship := Color("#383e4c").lerp(Color("#984a3b"), berth * 0.26)
		kit.block(self, Vector3(16, 4.0, 77), Vector3(-159, -4.0, z - 7), ship)
		kit.block(self, Vector3(13.5, 2.4, 64), Vector3(-159, -1.0, z - 7), Color("#58565e"))
		kit.block(self, Vector3(9.4, 7.0, 14), Vector3(-159, 3.2, z + 18), Color("#d3c0a4"))
		var detail := _detail_cell(Vector3(-145, 0, z))
		for index in range(8):
			var tint: Color = [Color("#b65747"), Color("#426d77"), Color("#be9360")][index % 3]
			var at := Vector3(-158 - (index % 2) * 5, 1.9, z - 29.0 + floori(index / 2.0) * 9)
			kit.block(detail, Vector3(4.1, 3.1, 7.7), at, tint)
			for rib in range(1, 6):
				kit.block(detail, Vector3(0.07, 2.86, 0.09),
					at + Vector3(2.06, 0, -3.9 + rib * 1.23), tint.lightened(0.24))
		for stack in range(3):
			var at := Vector3(-128.0 - stack * 2.4, -0.191, z + 3.4)
			scenery.place(detail, "crate", at, Vector3(1.8, 1.1, 1.8), stack * 0.47)
		_crane(z - 12.0)


func _crane(z: float) -> void:
	var gantry := GANTRY.instantiate() as Node3D
	gantry.position = Vector3(-136, -0.2, z)
	add_child(gantry)


func _build_highlands() -> void:
	for column in range(-2, 8):
		for row in range(-13, -2):
			var key := Vector2i(column, row)
			var mesh := _terrain_chunk(key)
			var tint := HIGH_GROUND.lightened(float(posmod(column + row, 4)) * 0.026)
			kit.material(tint).vertex_color_use_as_albedo = true
			kit.surface(self, mesh, tint, "grass")


func _build_vegetation() -> void:
	_tree = CylinderMesh.new()
	_tree.top_radius = 0.12
	_tree.bottom_radius = 1.0
	_tree.height = 2.8
	_tree.radial_segments = 5
	_tree.rings = 1
	var random := RandomNumberGenerator.new()
	random.seed = 406812
	for point_index in range(35, route.legacy_end - 9, 3):
		if route.points[point_index].z > -505:
			continue
		for side in SIDES:
			for index in range(3):
				var pad := 18.0 + float(index) * 11.0 + random.randf_range(0.0, 7.5)
				var point := route.points[point_index] + route.right_at(point_index) * pad * float(side)
				point.z += random.randf_range(-4.0, 4.0)
				var height := _terrain_surface(point.x, point.z)
				_tree_at(_detail_cell(point), Vector3(point.x, height, point.z), random)


# Match the rendered terrain triangles so trees sit on steep ground.
func _terrain_surface(x: float, z: float) -> float:
	var origin := Vector2(floorf(x / 16.0), floorf(z / 16.0)) * 16.0
	var u := (x - origin.x) / 16.0
	var v := (z - origin.y) / 16.0
	var b := _altitude(origin + Vector2(16, 0))
	var c := _altitude(origin + Vector2(0, 16))
	if u + v <= 1.0:
		return _altitude(origin) * (1.0 - u - v) + u * b + v * c
	return _altitude(origin + Vector2(16, 16)) * (u + v - 1.0) + (1.0 - v) * b + (1.0 - u) * c


func _tree_at(parent: Node3D, at: Vector3, random: RandomNumberGenerator) -> void:
	var height := random.randf_range(2.7, 7.1)
	var foliage := Color("#314a44").lightened(float(random.randi_range(0, 5)) * 0.038)
	var variant := "tree"
	if not _grove.is_empty():
		# Use two variants per cell to keep streamed tree draw calls bounded.
		var cell := CoastRoute.cell(at)
		variant = _grove[posmod(cell.x * 53 + cell.y * 97 + posmod(floori(at.x), 2), _grove.size())]
	var alternate := scenery.place(parent, variant, at - Vector3.UP * 0.16,
		Vector3(height * 0.46, height, height * 0.46), fposmod(at.x + at.z, TAU))
	if alternate != null:
		alternate.set_meta("grove_tree", true)
	var trunk := kit.block(parent, Vector3(0.17, height * 0.65, 0.17),
		at + Vector3.UP * height * 0.20, Color("#58493d"))
	if alternate != null:
		trunk.set_meta("standard_tree", true)
	for layer in range(2):
		var branch := MeshInstance3D.new()
		branch.mesh = _tree
		branch.material_override = kit.material(foliage.darkened(layer * 0.045))
		branch.rotation.y = random.randf_range(0.0, TAU)
		var width := height * (0.21 - layer * 0.051)
		branch.scale = Vector3(width, height * 0.30, width)
		branch.position = at + Vector3.UP * height * (0.50 + layer * 0.23)
		parent.add_child(branch)


func _terrain_chunk(key: Vector2i) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const STEPS := 8
	var vertices := PackedVector3Array()
	for row in range(STEPS + 1):
		for col in range(STEPS + 1):
			var at := Vector2(key) * CoastRoute.GRID + Vector2(col, row) * (CoastRoute.GRID / STEPS)
			vertices.append(Vector3(at.x, _altitude(at), at.y))
	for row in range(STEPS):
		for col in range(STEPS):
			var a := row * (STEPS + 1) + col
			var next := a + STEPS + 1
			for index in [a, a + 1, next, next, a + 1, next + 1]:
				var point := vertices[index]
				var rock := smoothstep(72.0, 182.0, point.y)
				var mottling := 0.88 + 0.12 * sin(point.x * 0.12 + point.z * 0.085)
				tool.set_color(Color("#7d997d").lerp(Color("#c4b8a4"), rock).lightened(mottling * 0.24))
				tool.add_vertex(point)
	tool.generate_normals()
	return tool.commit()


func _altitude(at: Vector2) -> float:
	var road := route.nearest_ground(at)
	var clearance := 2.9 + minf(road.x * 0.045, 5.3)
	var hill := 16.0 + 58.0 * _noise.get_noise_2d(at.x, at.y)
	hill += 56.0 * sin(at.x * 0.014 + at.y * 0.0045) ** 2
	var edge := smoothstep(42.0, 185.0, road.x)
	var foothills := road.y - clearance + hill * edge
	if at.y < -1390.0 and at.x > 455.0:
		var best := 72.0 * 72.0
		var cap := foothills
		for index in range(route.legacy_end, mini(route.legacy_end + 150, route.points.size())):
			var next := route.points[index]
			var distance := at.distance_squared_to(Vector2(next.x, next.z))
			if distance < best:
				best = distance
				cap = next.y - 3.4
		foothills = minf(foothills, cap)
	var blend := smoothstep(350.0, 515.0, -at.y)
	return lerpf(-2.1, foothills, blend)


func _build_tunnel() -> void:
	var concrete := Color("#68737f")
	for side in SIDES:
		var x := 7.5 * float(side)
		kit.solid(self, Vector3(1.1, 5.6, 48.0), Vector3(x, 2.52, -382), concrete)
	kit.solid(self, Vector3(16.1, 1.6, 48.0), Vector3(0, 5.9, -382), concrete)
	for index in range(6):
		var z := -361.0 - index * 8.1
		for side in SIDES:
			var lamp := kit.block(self, Vector3(0.6, 0.16, 1.25),
				Vector3(side * 5.5, 4.97, z), Color("#e3c998"))
			var shade := lamp.material_override as StandardMaterial3D
			shade.emission_enabled = true
			shade.emission = Color("#ffd7a1")
			shade.emission_energy_multiplier = 0.65


func _build_sites() -> void:
	for site in route.sites:
		var point: Vector3 = site["position"]
		var heading: Vector3 = site["pose"].basis.x
		var direction := signf(float(site["side"]))
		var mountain := point.z < CoastRoute.HARBOR_LIMIT
		if bool(site["garage"]):
			_build_garage(site, point, mountain)
		else:
			var center := point + heading * direction * 6.0
			kit.sign(self, site["name"].to_upper(), center, 8.8, Color("#a85a3e"))
			var post := kit.block(self, Vector3(0.38, 2.1, 0.38),
				center + Vector3.UP * 0.34, Color("#df9463"))
			post.rotation.y = PI / 4.0


func _build_garage(site: Dictionary, point: Vector3, mountain: bool) -> void:
	var pose: Transform3D = site["pose"]
	var street: Vector3 = route.points[site["index"]]
	var side := pose.basis.x
	var tint := Color("#345d65")
	var center := point + side * (16.5 if mountain else 9.2)
	if mountain:
		var turnout := kit.solid(
			self, Vector3(11.2, 0.65, 26.0), street + side * 11.85 - pose.basis.y * 0.36,
			Color("#6b7479")
		)
		turnout.basis = pose.basis
		turnout.set_meta("surface", "concrete")
		site["pose"] = Transform3D(pose.basis, street + side * 10.2 + Vector3.UP * 0.85)
		for end in [-1.0, 1.0]:
			var lip := kit.solid(
				self, Vector3(0.3, 0.56, 10.0),
				turnout.position + side * 5.35 + pose.basis.z * end * 7.28 + Vector3.UP * 0.57,
				Color("#a4afb4")
			)
			lip.basis = pose.basis
		kit.block(self, Vector3(13.0, 6.0, 25.0),
			turnout.position - Vector3.UP * 3.40, Color("#5d706b"))
	var office := Node3D.new()
	office.position = center
	office.rotation.y = pose.basis.get_euler().y
	add_child(office)
	kit.solid(office, Vector3(10, 4.5, 12), Vector3(0, 2.12, 0), tint)
	kit.block(office, Vector3(10.45, 0.24, 12.45), Vector3(0, 4.44, 0), Color("#32404e"))
	kit.block(office, Vector3(0.06, 2.7, 6.9), Vector3(-5.04, 1.39, 0), Color("#242e38"))
	for strip in range(1, 6):
		kit.block(office, Vector3(0.065, 0.048, 6.8), Vector3(-5.09, strip * 0.44, 0), Color("#647482"))
	kit.sign(office, site["name"].to_upper(), Vector3(-3, 0.9, 6.45), 9.8, tint)
	_lamp(office, Vector3(-4.7, 0, 8.0))


func _lamp(parent: Node, at: Vector3) -> void:
	var lamp := LAMP.instantiate() as Node3D
	lamp.position = at
	lamp.rotation.y = PI if at.x > 0 else 0.0
	parent.add_child(lamp)
	var bulb := OmniLight3D.new()
	bulb.position = Vector3(1.0, 5.9, 0)
	bulb.omni_range = 11.0
	bulb.omni_attenuation = 1.5
	bulb.light_color = Color("#ffbd80")
	bulb.light_energy = 2.1
	bulb.visible = false
	lamp.add_child(bulb)
	_lamps.append(bulb)


func set_night(enabled: bool) -> void:
	city.set_night(enabled)
	for bulb in _lamps:
		bulb.visible = enabled


func _batch_details() -> void:
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.roughness = 0.87
	for detail in _details.values():
		_batch_cell(detail, cube, finish)
		for child in detail.get_children():
			if child is Node3D and not child is MeshInstance3D and not child is MultiMeshInstance3D:
				_batch_cell(child, cube, finish)


func _batch_cell(group: Node3D, cube: BoxMesh, finish: StandardMaterial3D) -> void:
	var trim: Array[MeshInstance3D] = []
	var trunks: Array[MeshInstance3D] = []
	var branches: Array[MeshInstance3D] = []
	var low_poly_trees := {}
	for item in group.get_children():
		if not item is MeshInstance3D:
			continue
		if item.mesh is BoxMesh:
			if item.has_meta("standard_tree"):
				trunks.append(item)
			else:
				trim.append(item)
		elif item.mesh == _tree:
			branches.append(item)
		elif item.has_meta("grove_tree"):
			if not low_poly_trees.has(item.mesh):
				var batch: Array[MeshInstance3D] = []
				low_poly_trees[item.mesh] = batch
			low_poly_trees[item.mesh].append(item)
	_attach_batch(group, cube, finish, trim)
	var foliage := _attach_batch(group, _tree, finish, branches)
	if not low_poly_trees.is_empty():
		var bark := _attach_batch(group, cube, finish, trunks)
		scenery.track(foliage, false)
		scenery.track(bark, false)
		for mesh: Mesh in low_poly_trees:
			var replacement := _attach_batch(group, mesh, null, low_poly_trees[mesh])
			scenery.track(replacement, true)


func _attach_batch(parent: Node3D, shape: Mesh, finish: StandardMaterial3D,
		objects: Array[MeshInstance3D]) -> MultiMeshInstance3D:
	if objects.is_empty():
		return null
	var transforms := MultiMesh.new()
	transforms.transform_format = MultiMesh.TRANSFORM_3D
	transforms.use_colors = finish != null
	transforms.mesh = shape
	transforms.instance_count = objects.size()
	for index in range(objects.size()):
		var item := objects[index]
		var original := item.transform
		if item.mesh is BoxMesh:
			original.basis = original.basis.scaled(item.mesh.size)
		transforms.set_instance_transform(index, original)
		if finish != null:
			transforms.set_instance_color(index, item.material_override.albedo_color)
		else:
			scenery.forget(item)
		item.free()
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = transforms
	batch.material_override = finish
	parent.add_child(batch)
	return batch


func _detail_cell(at: Vector3) -> Node3D:
	var key := CoastRoute.cell(at)
	if not _details.has(key):
		var detail := Node3D.new()
		detail.name = "Detail_%d_%d" % [key.x, key.y]
		_details[key] = detail
	return _details[key]


func stream_at(at: Vector3) -> void:
	city.stream_at(at)
	var origin := CoastRoute.cell(at)
	if origin == _origin:
		return
	_origin = origin
	_pending_details.clear()
	for key in _details:
		var detail := _details[key]
		var distance := (key - origin).abs()
		var in_range := distance.x <= _detail_range and distance.y <= _detail_range
		if in_range and detail.get_parent() == null:
			_pending_details.append(key)
		elif not in_range and detail.get_parent() != null:
			remove_child(detail)
	_pending_details.sort_custom(_near_first)
	set_process(not _pending_details.is_empty())


func set_detail_range(cells: int, at: Vector3) -> void:
	if _detail_range == cells:
		return
	_detail_range = cells
	_origin = Vector2i(65536, 65536)
	stream_at(at)


func _near_first(a: Vector2i, b: Vector2i) -> bool:
	return (a - _origin).length_squared() < (b - _origin).length_squared()


func _process(_delta: float) -> void:
	add_child(_details[_pending_details.pop_front()])
	if _pending_details.is_empty():
		set_process(false)


func _exit_tree() -> void:
	for detail in _details.values():
		if detail.get_parent() == null:
			detail.free()


func visible_detail_count() -> int:
	var count := 0
	for detail in _details.values():
		count += int(detail.get_parent() != null)
	return count
