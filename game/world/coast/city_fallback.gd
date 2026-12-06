extends RefCounted

# Original street plan used in the distributable edition.
static func tile(district: int) -> Dictionary:
	var data := {"size": 2600, "grid_size": 29, "terrain": [], "water_mesh": {},
		"road_mesh": {"vertices": [], "indices": []}, "roads": [], "widths": [],
		"curbs": [], "buildings": [], "trees": []}
	for z in 29:
		for x in 29:
			var coast := smoothstep(0.0, 9.0, float(z))
			var hills := (15.0 + 9.0 * sin(x * 0.21) + 9.0 * sin(z * 0.35)) * coast
			data.terrain.append(3.0 + hills * (0.3 + district * 0.6))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1101 + district
	var spacing := 130.0
	for axis in range(-9, 10):
		var offset := axis * spacing
		_street(data, Vector2(offset, -1300), Vector2(offset, 1300), 12.0)
		_street(data, Vector2(-1300, offset), Vector2(1300, offset), 12.0)
	for z in range(-9, 9):
		for x in range(-9, 9):
			var origin := Vector2(x, z) * spacing
			# Clockwise in source x/z, with the sidewalk on the lot side of the curb.
			var a := origin + Vector2.ONE * 6.0
			var b := origin + Vector2.ONE * (spacing - 6.0)
			data.curbs.append([a.x, a.y, a.x, b.y, b.x, b.y, b.x, a.y])
			if posmod(x * 7 + z * 11 + district, 17) == 0:
				for lane in range(4):
					for tree in range(5):
						var px := origin.x + 20 + lane * 27 + rng.randf_range(-4, 4)
						var pz := origin.y + 17 + tree * 24 + rng.randf_range(-4, 4)
						data.trees.append_array([px, pz])
				continue
			for side: float in [24.0, 86.0]:
				for shift: float in [22.0, 78.0]:
					var p := origin + Vector2(side, shift)
					var w := rng.randf_range(18, 29)
					var depth := rng.randf_range(27, 39)
					var outline := [p.x, p.y, p.x + w, p.y, p.x + w, p.y + depth,
						p.x, p.y + depth]
					var height := rng.randf_range(6.5, 22.0)
					if district == 1 and absi(x) < 5 and absi(z) < 4:
						height *= 2.8
					data.buildings.append([outline, 0.0, height])
	return data


static func _street(data: Dictionary, a: Vector2, b: Vector2, width: float) -> void:
	# Break the marking path at every junction, preserving space for turning traffic.
	var blocks := roundi(a.distance_to(b) / 130.0)
	for j in blocks:
		var p := a.lerp(b, float(j) / blocks)
		var q := a.lerp(b, float(j + 1) / blocks)
		data.roads.append([p.x, p.y, q.x, q.y])
		data.widths.append(width)
	var side := (b - a).orthogonal().normalized() * width * 0.5
	var segments := ceili(a.distance_to(b) / 26.0)
	var mesh: Dictionary = data.road_mesh
	for i in segments:
		var start := a.lerp(b, i / float(segments))
		var end := a.lerp(b, (i + 1) / float(segments))
		var offset := floori(mesh.vertices.size() / 3.0)
		for corner in [start + side, start - side, end - side, end + side]:
			mesh.vertices.append_array([corner.x, 0.0, corner.y])
		mesh.indices.append_array([offset, offset + 1, offset + 2, offset, offset + 2, offset + 3])
