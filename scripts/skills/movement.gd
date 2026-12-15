extends Node
class_name Movement

@onready var player :Player= $".."
@onready var field : Field = get_tree().current_scene
var headed_ball := false

@warning_ignore("unused_parameter")
func _unhandled_key_input(event: InputEvent) -> void:
	
	if !player.using_move and player.mode == "player":
		if Input.is_action_just_pressed("q"):
			dribble(0.3)
		if Input.is_action_just_pressed("e"):
			tackle_and_dash(false, false)

func gk_throw(power := 90.0, custom_dir := Vector3()) -> void:
	var ball := player.ball
	player.shooting = true
	player.using_move = true
	var dir := custom_dir if custom_dir != Vector3() else Vector3(0,-0.5,1)
	SB.fov_change(player, 75, 55, 1.0, SB.Interp.EXPO_IN)
	await SB.wait(0.5)
	SB.fov_change(player, 55, 85, 0.5, SB.Interp.EXPO_IN)
	SB.kick(player, dir, power, true, 1.4, true)
	ball.can_grab = false
	await SB.wait(0.5)
	SB.fov_change(player, 85, 75, 0.5, SB.Interp.EXPO_IN)
	ball.can_grab = true
	player.shooting = false
	player.using_move = false

func gk_tackles(dir := 0.0, custom_velocity := false, velocity := 0.0, dribbleable := false) -> void:
	player.using_move = true
	player.velocity = Vector3.ZERO
	var tackle_velocity := 27.5 if !custom_velocity else velocity
	var tackle_time := 1.0
	var tackle_radius := 3.0
	var front := float(dir == 0.0)
	var final_dir := Vector3(dir,0,-front) * tackle_velocity
	SB.velocity(player, true, final_dir, tackle_time, \
	0.66, 0.01, false, true)
	@warning_ignore("integer_division")
	for i in int(tackle_time * 100) / 2:
		if player.stun_time: break
		if player.ball != null: break
		SB.hitbox(player, Vector3(1.5,1.0,1.5) * tackle_radius, final_dir / tackle_velocity, \
		0.006, SB.HitboxTargets.BALL if (field.match_ball != null and \
		field.match_ball.current_owner == null) else SB.HitboxTargets.PLAYERS)
		var x :Dictionary= await SB.hitbox(player, Vector3(1.5,1.0,1.5) * tackle_radius, final_dir / tackle_velocity, \
		0.006, SB.HitboxTargets.PLAYERS, true, false)
		if x.collided:
			var target := x.collided as Player
			target.tackled(player, 3.0, !dribbleable)
			if target.dribbling and dribbleable:
				break
	@warning_ignore("integer_division")
	for i in int(tackle_time * 100) / 2:
		if player.stun_time: break
		if player.ball != null: break
		SB.hitbox(player, Vector3(1.5,1.0,1.5) * tackle_radius / 3, Vector3.ZERO, \
		0.006, SB.HitboxTargets.BALL if (field.match_ball != null and \
		field.match_ball.current_owner == null) else SB.HitboxTargets.PLAYERS)
		var x :Dictionary= await SB.hitbox(player, Vector3(1.5,1.0,1.5) * tackle_radius / 3, Vector3.ZERO, \
		0.006, SB.HitboxTargets.PLAYERS, true, false)
		if x.collided:
			var target := x.collided as Player
			target.tackled(player, 3.0, !dribbleable)
			if target.dribbling and dribbleable:
				break
	SB.clear_velocities(player)
	player.current_gravity = player.gravity
	player.using_move = false

func tackle_and_dash(reset_position := false, tackle := true, pre_dir := "none") -> void:
	var init_pos := player.global_position
	var dir := Input.get_axis("a","d")
	if player.role == "gk":
		await gk_tackles(dir)
		return
	if headed_ball: headed_ball = false
	if tackle: dir = 0
	else:
		match pre_dir:
			"right":
				dir = 1
			"left":
				dir = -1
			_:
				pass
	if dir == 0 and player.ball == null:
		if "tackle" in player.cooldown_holder.cooldowns and !player.no_cooldown:
			return
		player.using_move = true
		SB.play_anim(player, "tackle", true, 0.1, 0.8)
		var tackle_duration := 0.9
		SB.velocity(get_parent(), true, Vector3(0,0,-7), tackle_duration, 0.915, 1.0)
		var enemy_tackled := SB._no_hit()
		for i in int(Engine.physics_ticks_per_second * tackle_duration):
			var enemy = enemy_tackled["collided"]
			if player.ball == null and enemy != null: 
				if enemy.ball != null:
					#TACKLEADA PASA AQUI <--------------------------------
					var target = enemy as Player
					SB.fov_change(player, 80, 75, 0.6, SB.Interp.EXPO_IN)
					SB.velocity(player, true, Vector3(0,0,-1), 0.4, 0.9, 1.0, true)
					target.tackled(player, 2)
					if target.dribbling:
						break
			enemy_tackled = await SB.hitbox(player, Vector3(2.5, 5.0, 2.5), Vector3(0, -2.5, 0), \
			(Engine.time_scale / Engine.physics_ticks_per_second) * 1, SB.HitboxTargets.PLAYERS, \
			true, false, false, true)
			if player.ball != null or headed_ball:
				SB.velocity(player, true, Vector3(0,0,-2), 0.1, 0.5, 0.25, true)
				SB.play_anim(player, "got_ball", true)
				if !player.is_on_floor():
					player.grab_ball_area.header(player.ball)
				break
		if reset_position: player.global_position = init_pos
		SB.clear_velocities(player)
		player.using_move = false
		player.cooldown_holder.add_cooldown("tackle", 2.0)
		return
	if "side_dash" in player.cooldown_holder.cooldowns and !player.no_cooldown:
		return
	SB.velocity(get_parent(), true, Vector3(dir * 8.5,0,0), 0.1, 0.8, 0.25, true)
	player.cooldown_holder.add_cooldown("side_dash", 2.0)

func dribble(dribble_time := 1.0) -> void:
	if ("dribble" in player.cooldown_holder.cooldowns or player.dribbling) and !player.no_cooldown:
		return
	if player.ball == null: return
	SB.play_anim(player, "dribble", true, 0.1, 1.1)
	player.dribbling = true
	var dir := Vector3(Input.get_axis("a","d"), 0 , Input.get_axis("w", "s"))
	var dash_duration := 0.1
	await SB.velocity(player, true, dir * 40, dash_duration, 0.625, 0.25, true)
	if (dribble_time - dash_duration >= 0): 
		await SB.wait(dribble_time - dash_duration)
	player.dribbling = false
	player.cooldown_holder.add_cooldown("dribble", 2.0)
