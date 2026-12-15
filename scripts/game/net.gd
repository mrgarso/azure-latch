extends Node3D
class_name Net

@onready var field : Field = get_tree().current_scene
@export var reset_ball := false
@export var ball_reset_position := Vector3.ZERO
@export var default_goal_value := 1
@export var gk_bot: Player
@export var gk_dive_area := 4.0
@export var gk_threshold := Vector3(gk_dive_area,100,gk_dive_area)
@export var time_between_dives := 0.75
@export var react_time := 0.25
@export var distance_react_scale := 0.0045
@export var gk_vulnerable_to_dribble := false
var last_dive := 0.0
var ball_to_follow : Ball = null
var gk_in_area := true
var point_selected := 0
var goal_value := 1
var throwing := false
var predicting := false
var reacting := false
var saving := false
var players : Array[Player] 
var nearest_player : Player = null


func _ready() -> void:
	find_nearest_player("", [gk_bot])
	field.ball_kicked.connect(predict_shot)
	ball_to_follow = field.match_ball

func find_nearest_player(team_needed := "", exclude : Array[Player] = []) -> void:
	players = field.get_players()
	nearest_player = null
	if team_needed == "":
		for i in players:
			if i in exclude: continue
			if nearest_player == null:
				nearest_player = i
			else:
				if gk_bot.global_position.distance_squared_to(i.global_position) < \
				gk_bot.global_position.distance_squared_to(nearest_player.global_position):
					nearest_player = i
	else:
		for i in players:
			if i in exclude: continue
			if i.team != team_needed: continue
			if nearest_player == null:
				nearest_player = i
			else:
				if gk_bot.global_position.distance_squared_to(i.global_position) < \
				gk_bot.global_position.distance_squared_to(nearest_player.global_position):
					nearest_player = i

func predict_shot(traj:PackedVector3Array) -> void:
	if saving or throwing or predicting or last_dive < time_between_dives: return
	predicting = true
	var saved_points: PackedVector3Array
	var ball_pos := field.match_ball.global_position
	var gk_pos := gk_bot.global_position
	var radius_sq := gk_dive_area * gk_dive_area
	var net_size : AABB = $Cylinder_002.global_transform * $Cylinder_002.get_aabb()
	
	for point in traj:
		if net_size.has_point(point): break
		if point.distance_squared_to(global_position) <= radius_sq * 1.6:
			saved_points.append(point)
			ball_pos = point
	if !saved_points.is_empty():
		field.match_ball.check_predict_points(saved_points)
		var time := (horizontal_distance_to_ball() * distance_react_scale) * 1.125
		await SB.wait(time)
		if ball_pos.y > gk_pos.y:
			gk_bot.jump()
			await SB.wait(0.03)
		
		await gk_dive_from_traj(saved_points)
	predicting = false

func gk_dive_from_traj(traj:PackedVector3Array) -> void:
	var average_coords := Vector3()
	for i in traj:
		average_coords += i
	average_coords /= traj.size()
	await dive(Vector3(average_coords.x, gk_bot.global_position.y, average_coords.z), 0.0)

func gk_dive(dir:Vector3) -> void:
	await dive(Vector3(dir.x, gk_bot.global_position.y, dir.z), 0.0)
	

func dive(dir:Vector3, extra_force := 0.0) -> void:
	if saving or throwing: return
	saving = true
	last_dive = 0.0
	gk_bot.look_at(dir)
	var force = clamp((horizontal_distance_to_ball() * distance_react_scale * 900), 2.5, 8.5) + extra_force
	if field.match_ball.curve_elapsed > 1.5:
		force = clamp((horizontal_distance_to_ball() * distance_react_scale * 900), 2.5, 25) + extra_force
	await gk_bot.moves.gk_tackles(0.0, true, force, gk_vulnerable_to_dribble)
	gk_bot.rotation = Vector3.ZERO
	saving = false

func _physics_process(delta: float) -> void:
	delta *= gk_bot.own_time_scale
	if throwing:
		find_nearest_player("", [gk_bot])
		gk_bot.look_at(nearest_player.global_position)
		return
	if !field.match_ball or saving or gk_bot.stun_time > 0.0 or gk_bot.using_move:
		return
	last_dive += delta
	
	var ball := field.match_ball
	var ball_pos := ball.global_position
	var gk_pos := gk_bot.global_position
	
	if gk_bot.ball != null: 
		gk_bot.ball.global_position = gk_bot.ball_holder.global_position
	
	if ball_pos.distance_squared_to(global_position) <= 215.0 and gk_bot.ball == null:
		if !reacting and last_dive >= time_between_dives:
			reacting = true
			if ball_pos.y > gk_bot.global_position.y:
				gk_bot.jump()
				await SB.wait(0.06)
			var now_pos: Vector3 = ball.global_position
			if now_pos.distance_squared_to(global_position) <= 215.0 and gk_bot.ball == null:
				await gk_dive(now_pos)
				if gk_bot.ball != null:
					await get_tree().create_timer(0.5).timeout
			reacting = false
		return
	
	var look_dir := Vector3(ball_pos.x, gk_pos.y, ball_pos.z)
	if gk_bot.global_position.distance_squared_to(look_dir) > 0.0002:
		gk_bot.look_at(look_dir)
	
	var target := Vector3(
		clampf(ball_pos.x, global_position.x - gk_dive_area * 1.7, global_position.x + gk_dive_area * 1.7),
		gk_pos.y,
		clampf(ball_pos.z, global_position.z - gk_dive_area, global_position.z + gk_dive_area)
	)
	
	var local_offset := gk_bot.global_basis.inverse() * ((target - gk_pos) / 5.0) * 0.25
	if gk_bot.ball == null:
		gk_bot.global_position.x = lerp(gk_bot.global_position.x ,clampf(gk_pos.x, global_position.x - gk_dive_area * 1.7, global_position.x + gk_dive_area * 1.7), delta * 2)
		gk_bot.global_position.z = lerp(gk_bot.global_position.z ,clampf(gk_pos.z, global_position.z - gk_dive_area, global_position.z + gk_dive_area), delta * 2)
		SB.velocity(gk_bot, false, local_offset, delta, 0.9, 1.0, true)
	else:
		gk_bot.global_position = lerp(gk_bot.global_position, global_position, delta * 5)
		if gk_bot.global_position.distance_to(global_position) < 10:
			gk_throw()
	

func horizontal_distance_to_ball() -> float:
	var ball_horizontal_location := field.match_ball.global_position
	ball_horizontal_location.y = 0
	return Vector3(global_position.x, 0, global_position.z).distance_to(ball_horizontal_location)
	

func gk_throw():
	find_nearest_player("", [gk_bot])
	throwing = true
	var ball := gk_bot.ball
	ball.can_goal = false
	ball.can_grab = false
	gk_bot.look_at(nearest_player.global_position)
	await gk_bot.moves.gk_throw(clamp(gk_bot.global_position.distance_to(nearest_player.global_position) * 1.5, 30, 90))
	await SB.wait(0.5)
	throwing = false
	ball.can_goal = true
	ball.can_grab = true
	return

func _on_goal_area_area_entered(area: Area3D) -> void:
	var target := area.get_parent()
	if target is not Ball: return
	target = target as Ball
	target.velocity = Vector3.ZERO
	throwing = false
	saving = false
	if target.current_owner != null: return
	if !target.can_goal: return
	SB.screen_flash(target.last_owner, Color(0.5,0.5,0.5, 0.4), 1.0)
	var goal_flash :PackedScene= load("res://scenes/ui_stuff/goal_flash.tscn")
	add_child(goal_flash.instantiate())
	SB.time_scale(0)
	SB.play_audio("res://audio/goal1_first4s_fade.wav", 30, target.last_owner)
	target.can_goal = false
	while gk_bot.own_time_scale < 1:
		await get_tree().physics_frame
		SB.time_scale((Engine.time_scale + 0.001) * 1.005)
	gk_bot.ball = target
	SB.time_scale(1)
	await SB.wait(0.65)
