extends PanelContainer
class_name PauseMenu

@export var player : Player
var main_menu_focused := true

func _on_continue_pressed() -> void:
	player.pause(true)

func _on_reload_pressed() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_options_pressed() -> void:
	make_visible(null)

func _on_continue_3_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

func make_visible(target_to_show : Control, target_to_hide : Control = null) -> void:
	if target_to_show != null:
		target_to_show.visible = true
	if target_to_hide != null:
		target_to_hide.visible = false
