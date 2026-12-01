extends "event_checks.gd"

var _campaign: Control
var _profile: Node


func _run() -> void:
	_profile = root.get_node("CampaignState")
	change_scene_to_file("res://scenes/foundation.tscn")
	await scene_changed
	current_scene.get_node("Card/Story").pressed.emit()
	await scene_changed
	_coast = current_scene
	_race = _coast.events
	var hud := _coast.get_node("Hud")
	_panel = hud._events
	_campaign = hud._campaign
	await _wait_frames(12)
	var brake: float = _coast.car.brake_force
	_check("Start Story loads the garage cutscene and driver setup",
		paused and _campaign.menu_open and _campaign._prototype != null
		and _campaign._scene_camera.current and _campaign._driver.visible)
	_campaign._driver.text = "Mika"
	_campaign._pronouns.select(1)
	_campaign._primary.pressed.emit()
	_campaign._primary.pressed.emit()
	_check("Restoration fits brake pads and pays the first 240 credits",
		_profile.profile.step == 1 and _profile.profile.name == "Mika"
		and _profile.profile.pronouns == "She / her" and _profile.profile.credits == 240
		and _coast.car.brake_force > brake and _coast.camera.current)
	_check("Cannot buy sport tires with the opening balance",
		not _profile.buy("tire_sport") and _profile.profile.credits == 240)
	await _test_margin()
	await _play_heat(2, 24.0, 2)
	await _play_heat(4, 20.5, 3)
	await _collect_recording(4, "dry_dock")
	await _play_heat(3, 21.0, 5)
	await _play_heat(5, 20.5, 6)
	_check("Finishing Last Permit starts Act 2", _campaign._chapter.text.contains("SWITCHBACKS"))
	await _play_heat(1, 17.2, 7)
	await _collect_recording(8, "third_marker")
	_check("Mission and event rewards fund an optional set of road sport tires",
		_profile.buy("tire_sport") and not _profile.buy("tire_sport"))
	await _play_heat(7, 19.0, 9)
	var choice := _campaign._buttons.get_child(1) as Button
	choice.pressed.emit()
	_check("Kenji’s pace-notes choice records support and adds the fog briefing",
		_profile.profile.step == 10 and _profile.profile.support == "notes"
		and _campaign._scene_lines.size() == 2)
	await _play_heat(9, 17.3, 11, true)
	await _play_heat(1, 17.2, 12)
	await _play_heat(9, 17.3, 13)
	_campaign._primary.pressed.emit()
	_campaign._primary.pressed.emit()
	_check("Filing Ada’s schedule completes both acts", _profile.profile.step == 14
		and _campaign._title.text == "Acts 1 and 2 complete")
	await _resume_story()
	print("Story checks finished with %d failure(s)" % _failures)
	quit(int(_failures > 0))


func _test_margin() -> void:
	for attempt in range(2):
		_campaign._primary.pressed.emit()
		while _race.stage == _race.Stage.COUNTDOWN:
			await physics_frame
		_race.elapsed = 46.0
		_race._finish()
		_panel._return.pressed.emit()
		await _wait_frames(8)
	_check("A wider qualifying margin is offered after two unsuccessful attempts",
		_profile.profile.step == 1 and _profile.profile.misses == 2
		and _campaign._buttons.get_child(1).text.contains("wider qualifying margin"))


func _play_heat(index: int, speed: float, next_step: int, fog := false) -> void:
	while _campaign._primary.text == "Next":
		_campaign._primary.pressed.emit()
	_campaign._primary.pressed.emit()
	await _wait_frames(8)
	if fog:
		_check("Hold Your Line temporarily adds fog to the mountain road",
			_coast.get_node("WorldEnvironment").environment.fog_density > 0.01)
	var was_chase: bool = _race.story_heat.has("lead")
	if was_chase:
		var distance: float = _race.rival.road_distance - _race.current.distances[_race.current.start]
		_check("Kenji drives a Rook and starts in the correct lead or chase position",
			_race.rival_name == "Kenji Aoki" and _race.rival._model.drive_layout == RedlineCar.Layout.ALL
			and is_equal_approx(distance, maxf(0.0, float(_race.story_heat.lead))))
	await _drive_event(index, speed)
	_check("Story objective advances to step %d" % next_step, _profile.profile.step == next_step)
	if _race.stage != _race.Stage.RESULT or _profile.profile.step != next_step:
		quit(1)
		return
	_panel._return.pressed.emit()
	await _wait_frames(8)
	if fog:
		_check("Leaving the field restores free-roam visibility",
			_coast.get_node("WorldEnvironment").environment.fog_density < 0.001)


func _collect_recording(next_step: int, id: String) -> void:
	while _campaign._primary.text == "Next":
		_campaign._primary.pressed.emit()
	_campaign._primary.pressed.emit()
	if id == "dry_dock":
		var pose := Transform3D(Basis.IDENTITY, _campaign._note_location + Vector3.UP * 0.85)
		_coast.car.reset_at(pose)
	await _wait_frames(14)
	_check("Approaching %s opens the in-world Ada recording" % id,
		_campaign.menu_open and _campaign._collecting and _campaign._line.text.begins_with("Ada"))
	_campaign._primary.pressed.emit()
	_check("Recording %s is saved before the next briefing" % id,
		_profile.profile.notes.has(id) and _profile.profile.step == next_step)


func _resume_story() -> void:
	var credits: int = _profile.profile.credits
	var paid: int = _profile.earn_medal("payout_test", "Bronze")
	var extra: int = _profile.earn_medal("payout_test", "Gold")
	_check("Medal rewards pay only the difference when improved",
		paid == 100 and extra == 200 and _profile.earn_medal("payout_test", "Silver") == 0
		and _profile.profile.credits == credits + 300)
	var copy: Node = _profile.get_script().new()
	root.add_child(copy)
	_check("Campaign save reloads both notes, credits, support and completion", copy.profile.step == 14
		and copy.profile.support == "notes" and copy.profile.credits == credits + 300
		and copy.profile.notes.size() == 2 and copy.profile.prep.has("tire_sport"))
	copy.queue_free()
	_campaign.close()
	change_scene_to_file("res://scenes/foundation.tscn")
	await scene_changed
	var button := current_scene.get_node("Card/Story") as Button
	_check("Title offers Continue Story for the saved campaign", button.text == "Continue Story")
	button.pressed.emit()
	await scene_changed
	await _wait_frames(6)
	var reopened: Control = current_scene.get_node("Hud")._campaign
	_check("Continuing Story opens the completed ledger", reopened.menu_open
		and reopened._title.text == "Acts 1 and 2 complete")
