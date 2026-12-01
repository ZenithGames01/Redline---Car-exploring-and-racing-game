extends SceneTree


func _initialize() -> void:
	_verify.call_deferred()


func _verify() -> void:
	var project_scene := str(ProjectSettings.get_setting("application/run/main_scene"))
	if change_scene_to_file(project_scene) != OK:
		_fail("main scene did not load")
		return

	await scene_changed
	var title := current_scene.get_node_or_null("Card/Title") as Label
	var quit_button := current_scene.get_node_or_null("Card/Quit") as Button
	if title == null or title.text != "REDLINE":
		_fail("title could not be read from the running scene")
		return
	if quit_button == null or not quit_button.has_focus():
		_fail("keyboard focus did not reach Quit")
		return
	if not quit_button.pressed.is_connected(current_scene._on_quit_pressed):
		_fail("Quit action is disconnected")
		return

	print("PASS foundation smoke: project entry scene, title, focus, and Quit connection")
	quit()


func _fail(reason: String) -> void:
	push_error("FAIL foundation smoke: " + reason)
	quit(1)
