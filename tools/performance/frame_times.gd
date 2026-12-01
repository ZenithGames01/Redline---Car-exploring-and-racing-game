extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var preferences := root.get_node("Preferences")
	var quality := 0 if "--performance" in OS.get_cmdline_user_args() else 1
	preferences.values.quality = quality
	preferences.apply()
	print("Quality · %s" % preferences.QUALITY[quality])
	change_scene_to_file("res://world/coast/cinder_coast.tscn")
	await scene_changed
	var coast := current_scene
	for scenario in ["Harbor Clear", "Dock Rain", "Switchback Fog"]:
		var position := Vector3(0, 0.83, 24)
		var weather := 1
		var hour := 17.1
		if scenario == "Dock Rain":
			position = Vector3(-96, 0.85, -185)
			weather = 2
			hour = 20.6
		if scenario == "Switchback Fog":
			position = coast.route.points[coast.route.index_at_z(-1100.0)] + Vector3.UP * 0.83
			weather = 3
		coast.car.reset_at(Transform3D(Basis.IDENTITY, position))
		coast.preview_photo(hour, weather)
		for frame in range(25):
			await process_frame
		var frames := PackedFloat32Array()
		var draw_calls := 0.0
		var start := Time.get_ticks_usec()
		for frame in range(60):
			await process_frame
			var now := Time.get_ticks_usec()
			frames.append((now - start) / 1000.0)
			start = now
			draw_calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		frames.sort()
		print("%s %s  P50 %.2f ms  P95 %.2f ms  P99 %.2f ms  Draws %.0f" % [
			str(root.size), scenario, frames[29], frames[56], frames[59], draw_calls / frames.size()])
	quit()
