extends PanelContainer
class_name SpawnSelector

@export var camera_3d: Camera3D

func _on_button_pressed() -> void:
	var field := get_parent() as Field
	if field == null:
		print("no papa?")
	field.add_player("", camera_3d.global_position, Vector3(0, camera_3d.rotation.y, 0))
	visible = false
	camera_3d.visible = false
	camera_3d.current = false
