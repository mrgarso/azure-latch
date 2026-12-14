extends Area3D
class_name GrabBallArea

signal ball_headed

@onready var actual_force := curvature_force * strength
@export var kick_modes :Array[float] = [0.1, 0.5]
@export var strength := 1.0
@export var shot_speed := 1.0
@export var kick_strengths :Array[float] = [10.0, 25.0, 75.0]
@export var ball_holder: Node3D
@export var ball_header_holder: Node3D
@export var player: Player
@export var camera_3d: Camera3D
@export var sidespin_amount := 2.5
@export var topspin_amount := 0.0
@export var time_for_curve := 3.0
@export var curvature_force := 0.2
@export var curve_pitch_power := 0.025

var ball : Ball = null:
	set(value):
		ball = value
		hold_time = 0.0
		if value != null:
			value.global_position = ball_holder.global_position
var can_grab := true
var volleying := false
var hold_time := 0.0
var kick_strength := 5.0
var ball_curve_friction := 1.0

func _physics_process(delta: float) -> void:
	delta *= player.own_time_scale
	if hold_time < kick_modes[0]:
		kick_strength = kick_strengths[0] * strength
	elif hold_time < kick_modes[1]:
		kick_strength = kick_strengths[1] * strength
	else:
		kick_strength = kick_strengths[2] * strength
	if ball:
		ball_holder.global_position = player.model.ball_holder.global_position
		ball.global_position = ball_holder.global_position
		if player.mode != "player": return
		if !player.using_move:
			ball_curve_friction = ball.curve_friction
			var pitch_up := clampf(player.spring_arm_3d.rotation.x, 0.0, PI / 2.0)
			player.model.set_modulate(Color(1,1,1, -pitch_up * 8.0 + 2), true)
			var pitch_scale := pow(cos(pitch_up), curve_pitch_power)
			
			var lateral_speed := ( -player.velocity.dot(player.sides) * player.speed_on_ball) / player.own_time_scale
			var curvature_dir: Vector3 = player.up * (sidespin_amount * -(lateral_speed * 2.0)) + player.sides * topspin_amount
			var effective_curve_force := curvature_force * strength * pitch_scale
			
			var friction := ball.curve_friction if ball else 0.0
			var lateral_dir_offset := ((lateral_speed / 50.0) * friction * sidespin_amount * \
			time_for_curve * effective_curve_force ) * 0.5
			if player.mode != "player": return
			
			
			if Input.is_action_pressed("m1"):
				
				if hold_time <= delta: SB.play_anim(player, "charge_kick", true, 0.3)
				else: SB.play_anim(player, "charge_kick", true, 0.3)
				player.shooting = true
				if hold_time < 1:
					hold_time += delta
				if ball:
					SB.kick(player, Vector3(0 + lateral_dir_offset, min(-pitch_up * 1.2, 0), 1), \
					kick_strength, false, shot_speed, true, curvature_dir, \
					time_for_curve, curvature_force)
			
			elif Input.is_action_just_released("m1") and hold_time:
				
				SB.play_anim(player, "release kick", true, -1, 1.5)
				player.model.set_modulate(Color(1,1,1,1), false)
				player.shooting = false
				if ball:
					SB.kick(player, Vector3(0 + lateral_dir_offset, min(-pitch_up * 1.2, 0), 1), \
					kick_strength, true, shot_speed, true, curvature_dir, \
					time_for_curve, curvature_force)
				hold_time = 0


func _input(_event: InputEvent) -> void:
	if player.mode != "player": return
	if !ball and !player.using_move and can_grab:
		if Input.is_action_pressed("m1") and Input.is_action_pressed("m2") and !volleying:
			volley()

func volley() -> void:
	var player_momentum := (player.forw * player.velocity).length()
	can_grab = false
	volleying = true
	#SB.fov_change(player, 75, 60, 0.55, SB.Interp.EXPO_IN)
	SB.play_anim(player, "volley", true, 0.1, 0.92 * (1 + (player_momentum * 0.01)))
	await SB.wait(0.1 * (1 - (player_momentum * 0.0075)), player.own_time_scale)
	SB.velocity(player, true, Vector3(0,3.2,0), 0.25 * (1 - (player_momentum * 0.0075)), 0.95, 160, true, true)
	await SB.wait(0.48 * (1 - (player_momentum * 0.0075)), player.own_time_scale)
	can_grab = true
	var x := await SB.hitbox(player, Vector3.ONE * (4 + player_momentum * 0.12), Vector3(0,2,0), 0.1, \
	SB.HitboxTargets.BALL)
	#SB.fov_change(player, 90, 75, 0.5)
	if x.collided != null:
		SB.afterimage(player, 1, 0.1, 1.0, Color(1,1,0,0.5))
		SB.play_audio("res://audio/power_kick.wav", 80, self)
		SB.screen_flash(player, Color(0.8,0.8,0.8,0.5), 0.5)
		SB.kick(player, Vector3(0, -0.05, 1), 75, true, 1.25)
	await SB.wait(0.33 * (1 - (player_momentum * 0.0075)))
	volleying = false

func header(target : Ball) -> void:
	SB.play_audio("res://audio/ball_kick_single.wav", 50, self)
	player.header_count += 1
	target.global_position = ball_header_holder.global_position
	if player.header_count >= 4:
		SB.kick(player, Vector3(0,-0.15,1), 75.0, true, shot_speed, \
		false, Vector3(), 0.0, 0.0)
	else:
		SB.kick(player, Vector3(0,-0.5 - ((player.forw * player.velocity).length() * 0.005),1), 30.0, true, shot_speed, \
		false, Vector3(), 0.0, 0.0)
	

func _on_area_entered(area: Node3D) -> void:
	var target :Node3D= area.get_parent()
	if target is Ball and can_grab and ball == null and target.current_owner == null and target.can_grab:
		target = target as Ball
		var height := target.global_position.y - player.global_position.y
		player.ball = target
		target.current_owner = player
		if !player.is_on_floor() and !player.using_move and !volleying and height > 0.0:
			header(target)

func _on_area_exited(area: Node3D) -> void:
	var _target :Node3D= area.get_parent()
	#if target is Ball:
		#print("ballin n't ", target)
		#target.current_owner = null
		#target.last_owner = player
