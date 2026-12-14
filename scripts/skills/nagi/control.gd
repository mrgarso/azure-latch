extends Move

@warning_ignore("unused_parameter")
static func use(target:Player=null, speed:=1.0, godmode:=false, vulnerable:=false):
	if target.can_move or !target.can_move:
		target.using_move = true
		
		if target.is_on_ground and !Input.is_action_pressed("space"):
			SB.clear_velocities(target)
			SB.fov_change(target, 60, 75, 0.8)
			var first_dash_velocity := -1.9
			var first_dash_duration := 1.2
			SB.velocity(target, true, Vector3(0, 0, first_dash_velocity), first_dash_duration, 0.97)
			var x := await SB.hitbox(target, Vector3.ONE * 5, Vector3.ZERO, first_dash_duration, SB.HitboxTargets.BALL)
			if x.collided != null:
				SB.fov_change(target, 80, 75, 0.1)
				SB.clear_velocities(target)
				SB.kick(target, Vector3(0,1,1), 45, true, 1.4, true)
				SB.velocity(target, true, Vector3(0, 0, -2.8), first_dash_duration, 0.98)
				await SB.wait(0.5)
				await SB.hitbox(target, Vector3.ONE * 5, Vector3.ZERO, first_dash_duration, SB.HitboxTargets.BALL)
			target.using_move = false
			return
		SB.play_anim(target, "Control_init", true, 0.1)
		SB.afterimage(target, 5, 0.15, 0.7, Color(0.3,0.1,0.8,0.2))
		SB.velocity(target, true, Vector3(0, 1.85, -0.7), 1.2, .97, 0.0, false, true)
		await SB.hitbox(target, Vector3.ONE * 5, Vector3.ZERO, 1.2, SB.HitboxTargets.BALL)
		if target.ball:
			SB.play_anim(target, "Control_catch", true, 0.1)
			SB.fov_change(target, 75, 50, 0.05)
			SB.clear_afterimages(target)
			SB.clear_velocities(target)
			SB.fov_change(target, 50, 75, 0.3)
			SB.velocity(target, true, Vector3(0, .4, 0), 0.8, 0.9, 0.0, true, true)
		target.using_move = false
		target.velocity.y = 0
