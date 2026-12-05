extends RefCounted

const CELL := 256.0
const LEAVES := [Color("#596c43"), Color("#506d55"), Color("#667843")]


func build(parent: Node3D, data: Dictionary, ground: RefCounted, district: int) -> void:
	var sites: Array = data.get("trees", [])
	if sites.is_empty():
		return
	var seedling := RandomNumberGenerator.new()
	seedling.seed = 51647 + district
	var trees_by_cell: Dictionary[Vector2i, Array] = {}
	for i in range(0, sites.size() - 1, 2):
		var local := Vector2(sites[i], sites[i + 1])
		var world: Vector2 = ground.to_world_xz(local)
		var key := Vector2i((world / CELL).floor())
		var at := world - Vector2(key) * CELL
		var root := Vector3(at.x, ground.height_local(local) - 0.13, at.y)
		var basis := Basis(Vector3.UP, seedling.randf_range(-PI, PI))
		basis = basis.scaled(Vector3.ONE * seedling.randf_range(0.70, 1.22))
		if not trees_by_cell.has(key):
			trees_by_cell[key] = []
		trees_by_cell[key].append(Transform3D(basis, root))
	var tree := _broadleaf(district)
	for key: Vector2i in trees_by_cell:
		var poses: Array = trees_by_cell[key]
		var instances := MultiMesh.new()
		instances.transform_format = MultiMesh.TRANSFORM_3D
		instances.mesh = tree
		instances.instance_count = poses.size()
		for i in poses.size():
			instances.set_instance_transform(i, poses[i])
		var cluster := MultiMeshInstance3D.new()
		cluster.name = "Canopy_%d_%d" % [key.x, key.y]
		cluster.position = Vector3(key.x * CELL, 0, key.y * CELL)
		cluster.visibility_range_end = 650.0
		cluster.multimesh = instances
		parent.add_child(cluster)


func _broadleaf(district: int) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bark := Color("#655744")
	var trunk := CylinderMesh.new()
	trunk.radial_segments = 6
	trunk.rings = 0
	trunk.bottom_radius = 0.20
	trunk.top_radius = 0.11
	trunk.height = 3.7
	_append(surface, trunk, Transform3D(Basis.IDENTITY, Vector3.UP * 1.85), bark)
	var leaves := SphereMesh.new()
	leaves.radial_segments = 7
	leaves.rings = 3
	leaves.radius = 1.0
	leaves.height = 2.0
	var shade: Color = LEAVES[district]
	for i in range(4):
		var angle := i * 2.4
		var tip := Vector3(cos(angle) * 1.18, 3.65 + i * 0.24, sin(angle) * 1.18)
		var stem := Vector3.UP * (1.97 + i * 0.25)
		var midpoint := (tip + stem) * 0.5
		var direction := tip - stem
		var fork := Basis(Quaternion(Vector3.UP, direction.normalized()))
		fork = fork * Basis.from_scale(Vector3(0.53, direction.length() / trunk.height, 0.53))
		_append(surface, trunk, Transform3D(fork, midpoint), bark)
		var scale := Basis.from_scale(Vector3(1.7, 1.7 + i * 0.09, 1.6))
		_append(surface, leaves, Transform3D(scale, tip), shade.lightened(0.025 * i))
	_append(surface, leaves, Transform3D(Basis.from_scale(Vector3(1.8, 1.72, 1.66)),
		Vector3(0.12, 5.17, -0.07)), shade.lightened(0.08))
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.94
	surface.set_material(material)
	surface.index()
	return surface.commit()


func _append(surface: SurfaceTool, primitive: PrimitiveMesh,
		pose: Transform3D, tint: Color) -> void:
	var arrays := primitive.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var normal_basis := pose.basis.inverse().transposed()
	for index in indices:
		surface.set_color(tint)
		surface.set_normal((normal_basis * normals[index]).normalized())
		surface.add_vertex(pose * points[index])
