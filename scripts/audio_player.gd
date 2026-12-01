extends AudioStreamPlayer3D
class_name AudioPlayer

var holder : Node3D = null

func _process(delta: float) -> void:
	if holder:
		global_position = holder.global_position
