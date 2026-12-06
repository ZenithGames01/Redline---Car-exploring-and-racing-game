extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var args := OS.get_cmdline_user_args()
	var preferences := root.get_node("Preferences")
	var quality := 0 if "--performance" in args else 1
	preferences.values.quality = quality
	if "--districts" in args:
		preferences.values.world_style = 2 if "--high-poly" in args else 1
	preferences.apply()
	print("Quality · %s   World style · %d" % [preferences.QUALITY[quality],
		preferences.values.world_style])
	change_scene_to_file("res://world/coast/cinder_coast.tscn")
	await scene_changed
	var coast := current_scene
	if "--districts" in args:
		var city = coast.land.city
		var districts: Array = city.district_entries()
		for index in range(districts.size()):
			await _scenario(coast, districts[index].name, city.district_spawns[index], 15.5, 1)
	else:
		await _scenario(coast, "Harbor Clear", Transform3D(Basis.IDENTITY, CoastRoute.START), 17.1, 1)
		var dock := Transform3D(Basis.IDENTITY, Vector3(-96, 0.85, -185))
		await _scenario(coast, "Dock Rain", dock, 20.6, 2)
		var mountain: Vector3 = coast.route.points[coast.route.index_at_z(-1100.0)]
		await _scenario(coast, "Switchback Fog",
			Transform3D(Basis.IDENTITY, mountain + Vector3.UP * 0.83), 17.1, 3)
	quit()

func _scenario(coast: Node3D, title: String, pose: Transform3D, hour: float, sky: int) -> void:
	coast.car.reset_at(pose)
	coast.camera.snap()
	coast.preview_photo(hour, sky)
	for frame in range(30):
		await process_frame
	var frames := PackedFloat32Array()
	var draw_calls := 0.0
	var triangles := 0.0
	var start := Time.get_ticks_usec()
	for frame in range(60):
		await process_frame
		var now := Time.get_ticks_usec()
		frames.append((now - start) / 1000.0)
		start = now
		draw_calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		triangles += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	frames.sort()
	print("%s %s  P50 %.2f ms  P95 %.2f ms  P99 %.2f ms  Draws %.0f  Primitives %.0f" % [
		str(root.size), title, frames[29], frames[56], frames[59], draw_calls / frames.size(),
		triangles / frames.size()])
