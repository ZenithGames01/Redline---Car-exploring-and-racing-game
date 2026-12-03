extends CenterContainer

const SETTINGS := preload("res://settings/settings_menu.gd")

var _settings: Control


func _ready() -> void:
	%Explore.grab_focus()
	$Card/Quit.visible = not OS.has_feature("web")
	_settings = SETTINGS.new()
	add_child(_settings)
	_settings.top_level = true
	_settings.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings.closed.connect(_close_settings)
	%Story.text = "Continue Story" if CampaignState.profile.step > 0 else "Start Story"
	var window := get_tree().root
	if window.has_meta(&"redline_cli_route_consumed"):
		return
	window.set_meta(&"redline_cli_route_consumed", true)
	var arguments := OS.get_cmdline_user_args()
	if "--story" in arguments:
		_on_story_pressed.call_deferred()
	elif "--cinder-coast" in arguments or "--coast-events" in arguments:
		_on_explore_pressed.call_deferred()
	elif "--garage" in arguments:
		_on_garage_pressed.call_deferred()
	elif "--test-track" in arguments:
		_on_drive_pressed.call_deferred()


func _on_quit_pressed() -> void:
	get_tree().quit()


func _on_drive_pressed() -> void:
	get_tree().change_scene_to_file("res://world/test_track.tscn")


func _on_garage_pressed() -> void:
	get_tree().change_scene_to_file("res://garage/garage.tscn")



func _on_story_pressed() -> void:
	get_tree().root.set_meta(&"story_mode", true)
	get_tree().change_scene_to_file("res://world/coast/cinder_coast.tscn")


func _on_explore_pressed() -> void:
	get_tree().root.remove_meta(&"story_mode")
	get_tree().change_scene_to_file("res://world/coast/cinder_coast.tscn")


func _on_settings_pressed() -> void:
	$Card.hide()
	_settings.open()


func _close_settings() -> void:
	$Card.show()
	$Card/Settings.grab_focus()
