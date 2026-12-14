extends Node
class_name SkillBuilder

var players_positions : Dictionary[Player, Vector3]
var queantity_of_audios := 100
var current_audio := 0
var audio_holder := Node.new()

func _ready() -> void:
	
	audio_holder.name = "audio_holder"
	add_child(audio_holder)
	for i in queantity_of_audios:
		audio_holder.add_child(AudioPlayer.new())

func play_camera(parent : Node3D, anim_name : String) -> void:
	pass

func camera(parent : Node3D, target : Node3D = null, position := Vector3(), rotation := Vector3(), \
final_position := Vector3(), final_rotation := Vector3()) -> void:
	pass

func play_audio(path : String, volume := 100.0, holder : Node3D = null, type := "sfx") -> void:
	var selected :AudioPlayer= audio_holder.get_child(current_audio)
	current_audio = (current_audio + 1) % queantity_of_audios
	if not ResourceLoader.exists(path):
		print("no existe este audio manolo")
	var audio := load(path) as AudioStream
	selected.type = type
	selected.stream = audio
	selected.volume_db = linear_to_db(volume / 100.0)
	selected.holder = holder
	selected.start.emit()

func velocity(target: Player,fade_out := false, direction := Vector3.ZERO, \
duration := 1.0, decay := 0.99, custom_gravity :float= target.gravity, override := false, reset_y := false) -> void:
	var imp := Impulse.new()
	var changed_gravity := custom_gravity != target.gravity
	if changed_gravity:
		target.current_gravity = custom_gravity
	if reset_y:
		target.velocity.y = 0.0
	direction *= 2
	imp.vec = direction * target.own_time_scale
	imp.override = override
	imp.gravity = custom_gravity
	target.impulses.append(imp)
	var elapsed := 0.0
	while elapsed < duration:
		await get_tree().physics_frame
		if not is_instance_valid(target):
			return
		if imp.cleared:
			break
		elapsed += get_physics_process_delta_time() * target.own_time_scale
		if fade_out:
			imp.vec *= pow(decay, target.own_time_scale)
	target.impulses.erase(imp)
	if changed_gravity:
		target.current_gravity = target.gravity
		for other in target.impulses:
			if not is_equal_approx(other.gravity, target.gravity):
				target.current_gravity = other.gravity

func clear_velocities(target : Player) -> void:
	for imp in target.impulses:
		imp.cleared = true
	target.impulses.clear()
	target.current_gravity = target.gravity

func play_anim(target : Player, anim_name : String, override := false, blend := -1.0, speed := 1.0) -> void:
	var ap := target.model.animation_player
	var custom_playing := ap.is_playing() and ap.current_animation not in target.DEFAULT_ANIMS
	speed *= target.own_time_scale
	if override or !custom_playing or ap.current_animation == anim_name:
		if ap.current_animation == anim_name:
			ap.stop()
		ap.play(anim_name, blend, speed)

func tackle(target : Player, tack := true, reset_pos := false, side := "none") -> void:
	if target.ball == null: await target.tackle(reset_pos, tack, side)

func is_looking_at(from: Node3D, target: Node3D, tolerance_deg := 5.0) -> bool:
	var forward := -from.global_transform.basis.z
	var to_target := target.global_position - from.global_position
	return forward.angle_to(to_target) <= deg_to_rad(tolerance_deg)

func wait(secs := 1.0, scale := 1.0, hooked_to : Player = null) -> void:
	var elapsed := 0.0
	if hooked_to:
		while elapsed < secs:
			await get_tree().physics_frame
			elapsed += get_physics_process_delta_time() * scale * hooked_to.own_time_scale
	else:
		while elapsed < secs:
			await get_tree().physics_frame
			elapsed += get_physics_process_delta_time() * scale

func afterimage(target: Player, quantity := 5, in_between := 0.1,
		duration := 1.0, custom_color := Color(1, 1, 1, 1), offset := Vector3.ZERO) -> void:
	#var skel := target.model.skeleton_3d as Skeleton3D
	var body_mesh := target.model.body as MeshInstance3D

	var holder := Node3D.new()
	holder.name = "afterimages of %s" % target.name
	get_tree().current_scene.add_child(holder)

	var materials: Array[StandardMaterial3D] = []
	for i in quantity:
		if not is_instance_valid(body_mesh) or holder == null:
			print(is_instance_valid(body_mesh), " ", holder == null)
			break
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = custom_color

		var img := MeshInstance3D.new()
		img.mesh = body_mesh.bake_mesh_from_current_skeleton_pose()
		img.material_override = mat
		holder.add_child(img)
		img.global_transform = body_mesh.global_transform
		img.global_position += offset
		materials.append(mat)

		await get_tree().create_timer(in_between).timeout
	if holder == null: return
	var tween := create_tween().set_parallel(true)
	for mat in materials:
		tween.tween_property(mat, "albedo_color:a", 0.0, duration)
	await tween.finished
	if holder == null: return
	holder.queue_free()

func clear_afterimages(target) -> void:
	var multi :Node3D= get_tree().current_scene.get_node(str("afterimages of ", target.name))
	if multi == null:
		return
	multi.queue_free()

enum Interp { CONST, LINEAR, SINE_IN, SINE_OUT, SINE_IN_OUT, EXPO_IN, EXPO_OUT, EXPO_IN_OUT }

func apply_interp(kind: Interp, t: float) -> float:
	match kind:
		Interp.CONST:       return 1.0 if t >= 1.0 else 0.0
		Interp.LINEAR:      return t
		Interp.SINE_IN:     return 1.0 - cos(t * PI / 2.0)
		Interp.SINE_OUT:    return sin(t * PI / 2.0)
		Interp.SINE_IN_OUT: return -(cos(PI * t) - 1.0) / 2.0
		Interp.EXPO_IN:     return 0.0 if t <= 0.0 else pow(2.0, 10.0 * t - 10.0)
		Interp.EXPO_OUT:    return 1.0 if t >= 1.0 else 1.0 - pow(2.0, -10.0 * t)
		Interp.EXPO_IN_OUT:
			if t <= 0.0: return 0.0
			if t >= 1.0: return 1.0
			if t < 0.5:  return pow(2.0, 20.0 * t - 10.0) / 2.0
			return (2.0 - pow(2.0, -20.0 * t + 10.0)) / 2.0
	return t

func fov_change(target: Player, from := 75.0, to := 75.0, duration := 1.0, kind := Interp.LINEAR) -> void:
	var tar_cam: Camera3D = target.camera_3d
	if tar_cam == null: return
	if tar_cam.has_meta("fov_tween"):
		var old: Tween = tar_cam.get_meta("fov_tween")
		if old and old.is_valid():
			old.kill()
	tar_cam.fov = from
	var tween := create_tween()
	tar_cam.set_meta("fov_tween", tween)
	tween.tween_method(
		func(t: float):
			if tar_cam == null: return
			tar_cam.fov = lerpf(from, to, apply_interp(kind, t)),
			0.0, 1.0, duration
	)

func save_position(target : Player = null, pos := Vector3(), id := "") -> void:
	players_positions

func screen_flash(target: Player, color := Color(1,1,1,1), duration := 1.0) -> void:
	var screen: CanvasLayer = target.get_node("screen_effects")
	for i in screen.get_child_count():
		var subject: Control = screen.get_child(i)
		if subject is TextureRect:
			subject.self_modulate = color
			var tween := create_tween()
			tween.tween_property(subject, "self_modulate", Color(color.r, color.g, color.b, 0), duration)

func image(target: Player, path) -> void:
	pass

func counter() -> void:
	pass

var stored_final_direction := Vector3.INF
var stored_curvature_dir := Vector3.INF
var stored_time_for_curve := -1.0
var stored_curvature_force := -1.0
var stored_ball_pos := Vector3.INF
var last_pred_msec := 0
func kick(target: Player = null, direction := Vector3(), force := 70.0, \
unattach := true, speed := 1.0, show_traj := false, \
curvature_dir := Vector3.ZERO,  time_for_curve := 0.0, curvature_force := 0.0, \
y_aimable := false, y_min := 0.0, y_max := 0.0) -> void:
	var subject: Ball = target.ball
	if subject == null:
		print("no has pateao nada macho")
		return
	var y_aim_dir :float= clamp(-target.spring_arm_3d.rotation.x, y_min, y_max)
	var aim_dir := (target.transform.basis * direction).normalized()
	if y_aimable: aim_dir.y += y_aim_dir
	var final_direction := -aim_dir * force
	curvature_dir = target.transform.basis.orthonormalized() * curvature_dir
	var traj_ball_traj := PackedVector3Array()
	subject.velocity = Vector3.ZERO
	speed *= target.own_time_scale
	if show_traj:
		var changed := final_direction.distance_to(stored_final_direction) > 0.005 \
			or curvature_dir.distance_to(stored_curvature_dir) > 0.005 \
			or subject.global_position.distance_to(stored_ball_pos) > 0.25 \
			or time_for_curve != stored_time_for_curve \
			or curvature_force != stored_curvature_force
		
		var now := Time.get_ticks_msec()
		var due := unattach or (now - last_pred_msec) >= 50
		if changed and due:
			last_pred_msec = now
			stored_ball_pos = subject.global_position
			
			stored_final_direction = final_direction
			stored_curvature_dir = curvature_dir
			stored_time_for_curve = time_for_curve
			stored_curvature_force = curvature_force
			var ball_traj := subject.predict_trajectory(final_direction, \
				240 / float(Engine.physics_ticks_per_second), \
				1.0 / Engine.physics_ticks_per_second, speed, \
				curvature_dir, time_for_curve, curvature_force)
			
			for i in range(0, ball_traj.size(), 2):
				traj_ball_traj.append(ball_traj[i])
			subject.trajectory_mesh.mesh = subject.build_traj_mesh(traj_ball_traj, \
				0.15, 3, Color(0, 0.25, 0, 1), 1)
		show(subject.trajectory_mesh)
	else:
		subject.trajectory_mesh.visible = false

	if unattach:
		target.model.set_modulate(Color(1,1,1,1), false)
		var field := get_tree().current_scene as Field
		var ball_traj := subject.predict_trajectory(final_direction, \
			240 / float(Engine.physics_ticks_per_second), \
			1.0 / Engine.physics_ticks_per_second, speed, \
			curvature_dir, time_for_curve, curvature_force)
		field.emit_signal("ball_kicked", ball_traj)
		subject.current_owner = null
		subject.last_owner = target
		subject.apply_impulse(final_direction, curvature_dir, time_for_curve, curvature_force)
		target.ball = null

func fade_and_hide(mesh_inst: MeshInstance3D, duration := 0.5) -> void:
	var mat := mesh_inst.material_override as StandardMaterial3D
	if mat == null:
		return
	mat.albedo_color.a = 1.0
	var tween := create_tween()
	tween.tween_property(mat, "albedo_color:a", 0.0, duration)
	tween.tween_callback(func(): mesh_inst.visible = false)

func show(mesh_inst: MeshInstance3D) -> void:
	var mat := mesh_inst.material_override as StandardMaterial3D
	if mat == null or mesh_inst == null:
		return
	mat.albedo_color.a = 1.0
	var tween := create_tween()
	tween.tween_property(mat, "albedo_color:a", 1.0, 0.0)
	tween.tween_callback(func(): mesh_inst.visible = true)

func delete(target: Node3D, seconds := 0.5) -> void:
	await get_tree().create_timer(seconds).timeout
	target.queue_free()

func spawn_plane_particles(target : Node3D, type := 0.0, duration := 1.0):
	var particles := GPUParticles3D.new()
	target.add_child(particles)
	await delete(particles, duration)

enum HitboxTargets {
	MAP = 1,
	PLAYERS = 2,
	BALL = 5
}

func hitbox(parent: Player, size := Vector3.ONE * 10, offset := Vector3.ZERO,
		duration := 1.0, target := HitboxTargets.BALL, include_ball_holder := false,
		include_not_ball_holder := true, include_teammates := false,
		include_enemies := true, steal := false) -> Dictionary:
	var shape := BoxShape3D.new()
	shape.size = size
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = false
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = offset
	collision.debug_color = Color(0.5, 0, 1)
	area.add_child(collision)
	parent.add_child(area)
	
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collide_with_areas = true
	query.collide_with_bodies = false
	query.collision_mask = 1 << (target - 1)
	
	var hit: Node3D = null
	var elapsed := 0.0
	while elapsed < duration:
		await get_tree().physics_frame
		
		elapsed += get_physics_process_delta_time() * parent.own_time_scale
		if not is_instance_valid(parent):
			return _no_hit()
		if target == HitboxTargets.BALL and parent.ball != null:
			break
		if not parent.can_grab_ball:
			continue
		if parent.get_world_3d() == null:
			return _no_hit()
		
		query.transform = collision.global_transform
		var space := parent.get_world_3d().direct_space_state
		for result in space.intersect_shape(query):
			var other: Node = result.collider.get_parent()
			if other == parent:
				continue
			if other is Ball or (other is Player and _is_valid_target(other, parent, include_ball_holder, include_not_ball_holder, include_teammates, include_enemies)):
				if other is Ball and other.current_owner != null:
					if !steal or other.current_owner == parent:
						continue
					other.current_owner.tackled(parent)
					if parent.ball != other:
						area.queue_free()
						return _no_hit()
				hit = other
				break
		if hit:
			break
	
	area.queue_free()
	if hit == null:
		return _no_hit()
	
	var info := {
		"collided": hit,
		"velocity": hit.velocity,
		"position": hit.global_position,
		"class": hit.get_script().get_global_name()
	}
	if hit is Ball:
		parent.ball = hit
		hit.global_position = parent.grab_ball_area.ball_holder.global_position
	return info

func _no_hit() -> Dictionary:
	return {"collided": null, "velocity": Vector3.ZERO, "position": Vector3.ZERO, "class": &""}
func _is_valid_target(target: Player, parent: Player, include_ball_holder: bool,
		include_not_ball_holder: bool, include_teammates: bool, include_enemies: bool) -> bool:
	if target == null or target == parent:
		return false
	
	var has_ball := target.ball != null
	if has_ball and not include_ball_holder: return false
	if not has_ball and not include_not_ball_holder: return false
	
	var is_teammate :bool= target.team == parent.team
	if is_teammate and not include_teammates: return false
	if not is_teammate and not include_enemies: return false
	
	return true

func time_scale(scale := 1.0) -> void:
	Engine.time_scale = scale

func player_state(target : Player = null, grab_ball := true, iframes := false, duration := 1.0) -> void:
	var before := {
		"grab": target.can_grab_ball,
		}
	target.can_grab_ball = grab_ball
	await wait(duration * 60)
	target.can_grab_ball = before.grab

func pop_up_camera(relative_to : Player, pos := Vector3(), rot := Vector3()) -> void:
	pass
