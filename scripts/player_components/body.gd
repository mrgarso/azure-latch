extends Node3D
class_name Model

@export var skeleton_3d: Skeleton3D
@export var body: MeshInstance3D
@export var animation_player: AnimationPlayer
@export var ball_holder: Node3D
@export var camera: Camera3D
var cutscene := false:
	set(val):
		cutscene = val
		camera.current = val

func set_modulate(mod : Color, transparent := true) -> void:
	for i in 2:
		pass
		#var mat :StandardMaterial3D= body.mesh.surface_get_material(i)
		#print(mat.transparency)
		#mat.albedo_color = mod
		#mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR if transparent \
		#else BaseMaterial3D.TRANSPARENCY_DISABLED
		#body.mesh.surface_set_material(i, mat)
