extends CenterContainer


func _ready() -> void:
	%Drive.grab_focus()


func _on_quit_pressed() -> void:
	get_tree().quit()


func _on_drive_pressed() -> void:
	get_tree().change_scene_to_file("res://world/test_track.tscn")
