extends SceneTree

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var profile := root.get_node("CampaignState")
	var daily := EventChallenge.daily(21600)
	_check("The daily course is deterministic and changes the following day",
		daily.legs == EventChallenge.daily(21600).legs
		and daily.legs != EventChallenge.daily(21601).legs)
	change_scene_to_file("res://world/coast/cinder_coast.tscn")
	await scene_changed
	var session: Node3D = current_scene.events
	var panel: Control = current_scene.get_node("Hud")._events
	panel.show_events()
	_check("Daily Challenge displays the course and opens from Coast Events",
		panel._daily.text.begins_with("Daily Challenge  ·  "))
	panel._daily.pressed.emit()
	_check("Choosing the daily challenge launches that day's configuration",
		session.current.id == panel._daily_run.legs[0] and session.stage == session.Stage.COUNTDOWN)
	session.leave()
	await _verify_rush(session, panel, profile)
	print("Challenge checks finished with %d failure(s)" % _failures)
	quit(int(_failures > 0))


func _verify_rush(session: Node3D, panel: Control, profile: Node) -> void:
	panel.show_events()
	panel._begin_rush()
	session.elapsed = 32.0
	session._finish()
	await process_frame
	_check("A missed medal ends the chain without paying credits",
		not session.challenge.has_next() and profile.profile.credits == 0
		and panel._retry.text == "Restart Rush")
	panel._retry.pressed.emit()
	_check("Restart Rush clears progress and takes the driver back to stage one",
		session.challenge.leg == 0 and session.challenge.medals == 0 and not paused)
	session.elapsed = 13.9
	session._finish()
	await process_frame
	_check("Gold on the first stage unlocks the next event with no advance payout",
		panel._return.text == "Start next event" and profile.profile.credits == 0)
	panel._return.pressed.emit()
	_check("Continuing goes straight to the second grid and retains the chain's medals",
		session.current.id == "salt_speed" and session.challenge.leg == 1
		and session.challenge.medals == 3 and session.stage == session.Stage.COUNTDOWN)
	session.gate_speed = 159.0
	session._finish()
	await process_frame
	panel._return.pressed.emit()
	session.package_intact = 98.0
	session._finish()
	await process_frame
	_check("Finishing Rush applies one reward from all three medals",
		session.challenge.complete() and profile.profile.credits == 180
		and profile.profile.medals.get("redline_rush") == "Silver")
	_check("Repeating the same Rush medal cannot farm the reward",
		profile.earn_medal("redline_rush", "Silver") == 0)
	panel._return.pressed.emit()
	_check("Leaving the challenge restores free roam", not session.active() and not paused)


func _check(label: String, result: bool) -> void:
	print(("%s " % ("PASS" if result else "FAIL")) + label)
	_failures += int(not result)
