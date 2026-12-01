extends CenterContainer


func _ready() -> void:
	%Drive.grab_focus()
	var window := get_tree().root
	if window.has_meta(&"redline_cli_route_consumed"):
		return
	window.set_meta(&"redline_cli_route_consumed", true)
	var arguments := OS.get_cmdline_user_args()
	if "--garage" in arguments:
		_on_garage_pressed.call_deferred()
	elif "--test-track" in arguments:
		_on_drive_pressed.call_deferred()


func _on_quit_pressed() -> void:
	get_tree().quit()


func _on_drive_pressed() -> void:
	get_tree().change_scene_to_file("res://world/test_track.tscn")


func _on_garage_pressed() -> void:
	get_tree().change_scene_to_file("res://garage/garage.tscn")
