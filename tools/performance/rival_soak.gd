extends SceneTree

const DT := 1.0 / 120.0
const DURATION := 30 * 60
const COURSES := [0, 2, 3, 4, 5, 6]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://world/coast/cinder_coast.tscn")
	await scene_changed
	var coast := current_scene
	coast.process_mode = Node.PROCESS_MODE_DISABLED
	var session: Node3D = coast.events
	var failures := 0
	var finishes := 0
	var at := 0
	var baseline := 0
	var peak_growth := 0
	for second in range(DURATION):
		if second % 120 == 0:
			if session.active():
				session.leave()
			session.rival_pace = [1.18, 1.0, 0.91, 0.84][at % 4]
			session.begin(COURSES[at % COURSES.size()])
			at += 1
		var rival: Node3D = session.rival
		for tick in range(120):
			var together := rival.position - rival.basis.x + rival.basis.z * 8.0
			rival.advance(DT, together)
			if not rival.position.is_finite() or not rival.basis.is_finite():
				failures += 1
				break
		if second % 120 == 119:
			finishes += int(rival.finished)
			session.leave()
			await process_frame
			await process_frame
			var nodes := get_node_count()
			if baseline == 0:
				baseline = nodes
			peak_growth = maxi(peak_growth, nodes - baseline)
	print("Rival soak · %d simulated minutes, %d starts, %d finishes, %d node growth, %d errors" % [
		DURATION / 60, at, finishes, peak_growth, failures,
	])
	quit(int(failures > 0 or finishes != at or peak_growth > 0))
