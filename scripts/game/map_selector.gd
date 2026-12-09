extends Control

const LEVELS_PATH := "res://scenes/selectable_maps/"

@export var container: VBoxContainer

func _ready() -> void:
	var levels := get_level_paths(LEVELS_PATH)
	for path in levels:
		var button := Button.new()
		button.text = path.get_file().get_basename().capitalize()
		button.pressed.connect(_on_level_pressed.bind(path))
		container.add_child(button)

func get_level_paths(dir_path: String) -> Array[String]:
	var result: Array[String] = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		push_error("Can't open " + dir_path)
		return result
	
	for file_name in dir.get_files():
		file_name = file_name.trim_suffix(".remap")
		if file_name.ends_with(".tscn") or file_name.ends_with(".scn"):
			result.append(dir_path.path_join(file_name))
	
	result.sort()
	return result

func _on_level_pressed(path: String) -> void:
	Online.load_map.rpc(path)
