extends Node3D
class_name Field

@warning_ignore("unused_signal")
signal ball_kicked(traj : PackedVector3Array)
const PLAYER_REF :Resource= preload("res://scenes/player.tscn")
@onready var current_match_seconds := match_seconds
@export var match_seconds := 360.0
@export var match_ball : Ball = null
@export var spawn_camera : Camera3D
var players : Array[Player]
var goal_scored := false
var positions := []


func _physics_process(delta: float) -> void:
	current_match_seconds -= delta
	for i in players:
		@warning_ignore("narrowing_conversion")
		i.ui.update_labels_time(current_match_seconds)

func get_players() -> Array[Player]:
	var list : Array[Player]
	for i in get_child_count(true):
		var current_child := get_child(i)
		if current_child.get_script() == Player:
			list.append(current_child)
	return list

func _ready() -> void:
	if match_ball == null:
		for i in get_children():
			if i is Ball:
				match_ball = i
				break
	if !spawn_camera:
		add_player(str(multiplayer.get_unique_id()))

@warning_ignore("unused_parameter")
@rpc("authority", "call_local", "reliable")
func goal(goaler : Player, amount : int, reset := false, \
reset_time := 1.0) -> void:
	#print(goaler, " MADE %s GOALLLLL, " %[amount])
	if !reset:return
	await get_tree().create_timer(reset_time).timeout
	for i in players:
		if i.has_method("goal_behaviour"): i.goal_behaviour()

@warning_ignore("unused_parameter")
func _process(delta: float) -> void:
	pass

@rpc("any_peer", "call_local")
func request_spwan(pos := Vector3.ZERO, rot := Vector3.ZERO) -> void:
	if not multiplayer.is_server():
		return
	
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = multiplayer.get_unique_id()
	print("spawn requested by: ", sender)
	
	if has_node(str(sender)):
		return
	
	for existing in players:
		if existing.mode == "player":
			add_player.rpc_id(sender, str(existing.name), existing.global_position, existing.rotation)
	
	add_player.rpc(str(sender), pos, rot)

@rpc("authority", "call_local", "reliable")
func add_player(id : String, pos := Vector3(), rot := Vector3()) -> void:
	if has_node(id):
		return
	var player_inst :Player= PLAYER_REF.instantiate()
	player_inst.name = id
	player_inst.set_multiplayer_authority(id.to_int())
	add_child(player_inst)
	player_inst.global_position = pos
	player_inst.rotation = rot
	players = get_players()
