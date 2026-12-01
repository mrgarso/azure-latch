extends Move


@warning_ignore("unused_parameter")
static func use(target:Player=null, speed:=1.0, godmode:=false, vulnerable:=false):
	SB.play_anim(target, "naruhaya_forward", true, 0.1, 0.8)
	target.using_move = true
	SB.fov_change(target, 75, 60, 0.35)
	await SB.wait(0.32)
	target.using_move = false
	SB.fov_change(target, 80, 75, 0.2)
	SB.velocity(target, true, Vector3(0,0,-25), 0.15, 0.75, 40.0, true, true)
