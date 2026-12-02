extends AudioStreamPlayer3D
class_name AudioPlayer

var holder : Node3D = null

func _process(delta: float) -> void:
	if holder and holder.is_inside_tree():
		global_position = holder.global_position
