extends CenterContainer


func _ready() -> void:
	if "--test-track" in OS.get_cmdline_user_args():
		_on_drive_pressed.call_deferred()
	else:
		%Drive.grab_focus()


func _on_quit_pressed() -> void:
	get_tree().quit()


func _on_drive_pressed() -> void:
	get_tree().change_scene_to_file("res://world/test_track.tscn")
