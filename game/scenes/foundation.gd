extends CenterContainer


func _ready() -> void:
	%Quit.grab_focus()


func _on_quit_pressed() -> void:
	get_tree().quit()
