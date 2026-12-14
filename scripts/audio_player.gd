extends AudioStreamPlayer3D
class_name AudioPlayer

signal start()

var holder : Node3D = null
var type := ""

func _ready() -> void:
	start.connect(func():
		volume_linear *= UsP.master_volume
		match type:
			"sfx":
				volume_linear *= UsP.sound_volume
			"music":
				volume_linear *= UsP.music_volume
		play())
		

func _process(delta: float) -> void:
	if holder and holder.is_inside_tree():
		global_position = holder.global_position
		if holder.has_meta("own_time_scale"):
			pitch_scale = holder.own_time_scale
