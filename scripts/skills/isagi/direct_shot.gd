extends Move


@warning_ignore("unused_parameter")
static func use(target:Player=null, speed:=1.0, godmode:=false, vulnerable:=false):
	var player_momentum := (target.forw * target.velocity).length()
	var pitch_up := clampf(target.spring_arm_3d.rotation.x, 0.0, PI / 2.0)
	target.model.set_modulate(Color(1,1,1, -pitch_up * 8.0 + 2), true)
	target.using_move = true
	SB.play_anim(target, "direct_shot", true, 0.1, (1 + (player_momentum * 0.005)),)
	SB.fov_change(target, 75, 70, 0.35, SkillBuilder.Interp.EXPO_IN)
	await SB.wait(0.4 * (1 - (player_momentum * 0.005)), target.own_time_scale)
	target.using_move = false
	SB.fov_change(target, 80, 75, 1.0, SkillBuilder.Interp.EXPO_OUT)
	var had_ball := target.ball != null
	if !had_ball:
		for i in 3:
			SB.velocity(target, true, Vector3(0,0,-1), 0.2, 0.9, 0.25, true, true)
			await SB.hitbox(target, Vector3(10,10,10), Vector3(), 0.1, SB.HitboxTargets.BALL,
			true, false, true, true, true)
	if target.ball != null:
		SB.play_audio("res://audio/gunshot_only.wav", 60.0, target)
		SB.kick(target, Vector3(0,-pitch_up * 0.35,1), 85, true, 1.3 if had_ball else 1.4, true, Vector3(-pitch_up,0,0), \
		1.0, 10.0, true, -0.5, 0.0, Color.BLUE, Color(0.2, 0.2, 2.0, 2.0))
	
