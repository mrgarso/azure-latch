extends Node3D
class_name Ball

@export var velocity := Vector3.ZERO
@export var gravity_force := Vector3(0, -30, 0)
##if radius is equals to 0.0, it will use its mesh radius instead
@export var radius := 0.0
@export var marker: Sprite3D
@export var speed_scale := 1.0
@export var restitution = 0.5
@export var air_friction := 0.5
@export var mesh: MeshInstance3D
@export var detection: Area3D
@export var trajectory_mesh: MeshInstance3D
@export var curve_friction := 1.0
@export var grab_cooldown := 0.3
@export var physics_steps := 6
@export var resting_threshold := 7.0
@export var ball_trail: Trail3D
@export var trail_trail: Trail3D
@export var omni_light_3d: Node3D
@export var shadow: Sprite3D
@export var current_owner : Player = null:
	set(value):
		current_owner = value
		if value != null:
			set_grab(false)
			trajectory_mesh.mesh = null
			marker.modulate = Color(1,1,1,0.25)
			if value.role != "gk":
				can_goal = true
		else:
			marker.modulate = Color(1,1,1,1)

var last_bounce := 0.0
var resting := true
var is_on_ground := true
var current_ground_time := 0.0
var current_grab_cooldown := 0.0
var can_grab: bool:
	get:
		return current_grab_cooldown <= 0.0
var curve_velocity := Vector3.ZERO
var last_owner : Player = null
var can_goal := true

func _ready() -> void:
	
	var area : CollisionShape3D = detection.get_child(0)
	area.shape.radius = mesh.mesh.radius
	if radius == 0.0:
		radius = mesh.mesh.radius
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	trajectory_mesh.material_override = mat
	trajectory_mesh.visible = false
	trajectory_mesh.top_level = true
	trajectory_mesh.global_transform = Transform3D.IDENTITY
	trajectory_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trajectory_mesh.extra_cull_margin = 16384.0
	_warm_up_trajectory()

func set_grab(value : bool) -> void:
	detection.set_collision_layer_value(3, value)
	

func _warm_up_trajectory() -> void:
	var saved_speed := speed_scale
	var pts := predict_trajectory(Vector3(5, 5, 0), 0.5, 1.0 / 60.0, 1.0)
	speed_scale = saved_speed  # predict_trajectory overwrites this
	trajectory_mesh.mesh = build_traj_mesh(pts, 0.1, 3)
	trajectory_mesh.visible = true
	for i in 8:
		await get_tree().process_frame
	trajectory_mesh.visible = false

@warning_ignore("shadowed_variable")
func simulate_step(pos:= Vector3(0,0,0), vel:= Vector3(0,0,0), delta:= 0.0, \
predicting := false, curvature := Vector3.ZERO, time_for_curvature := 1.0, \
curvature_force := 1.0, curve_time := 0.0, curve_ref_dir := Vector3.ZERO, \
fast_rays := false) -> Dictionary:
	delta *= speed_scale
	var decay = pow(air_friction, delta)
	var step_delta = delta / physics_steps
	vel.x *= decay
	vel.z *= decay
	var collided := false
	
	if current_owner == null or predicting:
		vel += gravity_force * delta
		var space_state := get_world_3d().direct_space_state
		
		var fast := fast_rays
		var snap_pos := pos
		var snap_vel := vel
		var snap_curve_time := curve_time
		
		while true:
			for i in physics_steps:
				if curvature != Vector3.ZERO and curve_ref_dir != Vector3.ZERO and time_for_curvature != 0:
					var magnus_dir = curvature.cross(curve_ref_dir).normalized()
					var t = clamp(curve_time / time_for_curvature, 0.0, 1.0)
					var curve_strength = sin(t * PI)
					
					var speed_before := vel.length()
					vel += magnus_dir * curvature.length() * curvature_force * curve_strength * step_delta
					if vel.length() > 0.001: vel = vel.normalized() * speed_before
					curve_time += step_delta
					
					var lateral_component = vel.dot(magnus_dir)
					var lateral_decay = pow(curve_friction, step_delta)
					vel -= magnus_dir * lateral_component * (1.0 - lateral_decay)
				
				var motion = vel * step_delta
				if motion.length() < 0.001:
					continue
				
				if fast:
					pos += motion
					continue
				
				var query := PhysicsRayQueryParameters3D.create(
					pos, pos + motion.normalized() * (motion.length() + radius))
				query.set_collision_mask(1)
				var result := space_state.intersect_ray(query)
				if result:
					pos = result.position - motion.normalized() * radius
					var bounced := vel.bounce(result.normal)
					var normal_part :Vector3 = bounced.dot(result.normal) * result.normal
					var tangent_part := bounced - normal_part
					vel = tangent_part + normal_part * restitution
					collided = true
					if !resting and !predicting:
						if last_bounce >= 0.1:
							var collider :Node3D= result.collider.get_parent()
							if collider is Net:
								SB.play_audio("res://audio/metalpipe.wav", velocity.length() + 50, collider)
							SB.play_audio("res://audio/ball_kick_single.wav", velocity.length() + 20, self)
						last_bounce = 0.0
				else:
					pos += motion
			
			if fast:
				var total := pos - snap_pos
				var dist := total.length()
				if dist > 0.001:
					var fast_query := PhysicsRayQueryParameters3D.create(
						snap_pos, pos + (total / dist) * radius)
					fast_query.set_collision_mask(1)
					if space_state.intersect_ray(fast_query):
						collided = true
						pos = snap_pos
						vel = snap_vel
						curve_time = snap_curve_time
						fast = false
						continue
			break
	
	return {"position": pos, "velocity": vel, "curve_time": curve_time,
		"curve_velocity": curve_velocity, "curvature": curvature, "collided" : collided}

func _physics_process(delta: float) -> void:
	delta *= speed_scale
	last_bounce += delta
	if current_grab_cooldown <= 0.0: set_grab(current_owner == null)
	if current_owner:
		trajectory_mesh.global_position = global_position
		ball_trail.lifetime = 0
		trail_trail.lifetime = ball_trail.lifetime
	else:
		if global_position.y < -20:
			global_position.y += 30
		var result = simulate_step(global_position, velocity, delta, false, \
			curvature, time_for_curvature, curvature_force, curve_elapsed, curve_ref_dir)
		resting = (velocity.length() * speed_scale) < (resting_threshold * speed_scale)
		global_position = result.position
		velocity = result.velocity
		curve_elapsed = result.curve_time
		curvature = result.curvature
		ball_trail.lifetime = (velocity.length() * 0.005)
		trail_trail.lifetime = ball_trail.lifetime
		shadow.pixel_size = 0.01 * (position.y * .25)
		if !resting:
			is_on_ground = false
		else:
			is_on_ground = true
		current_grab_cooldown -= delta

func set_ball_light(col := Color(1,1,1,1)) -> void:
	pass

@warning_ignore("shadowed_variable")
func predict_trajectory(start_vel:= Vector3(0,0,0), \
seconds:= 1.0, dt:= (1.0/60.0), speed := 1.0, \
curvature := Vector3.ZERO, time_for_curvature := 1.0, curvature_force := 1.0) -> PackedVector3Array:
	speed_scale = speed
	var points := PackedVector3Array()
	var min_dist_sq := 0.9 * 0.9
	var pos := global_position
	var vel := start_vel                      
	var curve_time := 0.0
	var func_curve_ref_dir := start_vel.normalized()
	points.append(pos)
	var last_kept := pos
	var collisions_showable := 15
	for i in int(seconds / dt):
		var result = simulate_step(pos, vel, dt, true,
		curvature, time_for_curvature, curvature_force, curve_time, func_curve_ref_dir, \
		true)
		pos = result.position
		vel = result.velocity
		curve_time = result.curve_time
		
		if pos.distance_squared_to(last_kept) >= min_dist_sq:
			points.append(pos)
			last_kept = pos
		if result.collided and collisions_showable > 0:
			collisions_showable -= 1
			points.append(pos)
			last_kept = pos
	
	if pos != last_kept:
		points.append(pos)
	#check_predict_points(traj_ball_points.points, true, 0, traj_ball_points.collided_or_goal)
	
	return points

func check_predict_points(points: PackedVector3Array, clear := true, custom_number := 0, collided:= PackedVector2Array()) -> void:
	if clear: 
		for n in get_tree().get_nodes_in_group("p_point"):
			n.queue_free()
	if clear: 
		for n in get_tree().get_nodes_in_group("m_point"):
			n.queue_free()
	
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1,0,1,0.5)
	
	for i in points.size():
		if i >= collided.size() or collided.size() == 0:
			continue
			if collided[i].x != 0:
				continue
		var label := Label3D.new()
		var test_mesh := MeshInstance3D.new() as MeshInstance3D
		test_mesh.mesh = SphereMesh.new()
		test_mesh.mesh.radius = .25
		test_mesh.mesh.height = .5
		test_mesh.material_override = mat
		get_tree().current_scene.add_child(label)
		get_tree().current_scene.add_child(test_mesh)
		label.name = "p_point %d" % i
		test_mesh.name = "m_point %d" % i
		if custom_number != 0:
			label.text = str(custom_number)
		else:
			label.text = str(collided[i].x)
		label.pixel_size = 0.025
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.add_to_group("p_point")
		test_mesh.add_to_group("m_point")
		label.global_position = points[i] + Vector3.UP * (label.pixel_size * 25)
		test_mesh.global_position = points[i]

func build_traj_mesh(points: PackedVector3Array, traj_radius := 1.0, sides := 3, \
color := Color(1,0,1), min_dist := 0.5) -> ArrayMesh:
	if points.size() < 2:
		return ArrayMesh.new()
	var local_points := PackedVector3Array()
	for i in points:
		var new_point := i - global_position
		local_points.append(new_point)
	# Thin out points: keep a point only if it is at least min_dist
	# away from the last point we kept.
	if min_dist > 0.0:
		var filtered := PackedVector3Array()
		filtered.append(local_points[0])
		for i in range(1, local_points.size()):
			if local_points[i].distance_to(filtered[filtered.size() - 1]) >= min_dist:
				filtered.append(local_points[i])
		#call_deferred("check_predict_points", filtered)
		#check_predict_points(filtered)
		
		# Always end exactly on the final point.
		var final_p := local_points[local_points.size() - 1]
		if filtered[filtered.size() - 1] != final_p:
			if filtered.size() > 1 and final_p.distance_to(filtered[filtered.size() - 2]) < min_dist:
				# Last kept point is too close to the end: replace it instead of adding a tiny segment.
				filtered[filtered.size() - 1] = final_p
			else:
				filtered.append(final_p)
		
		if filtered.size() < 2:
			return ArrayMesh.new()
		local_points = filtered
	
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	
	var last := local_points.size() - 1
	var rings : Array[PackedVector3Array] = []
	var ring_radii: Array[float] = []
	
	for i in local_points.size():
		var p := local_points[i]
		var dir := Vector3()
		if i == 0:
			dir = (local_points[i + 1] - p).normalized()
		elif i == last:
			dir = (p - local_points[i - 1]).normalized()
		else:
			dir = (local_points[i + 1] - local_points[i - 1]).normalized()
		var up_ref := Vector3.RIGHT
		if abs(dir.dot(Vector3.UP)) < 0.99:
			up_ref = Vector3.UP
		var right := dir.cross(up_ref).normalized()
		var up := right.cross(dir).normalized()
		
		var safe_radius := traj_radius
		if i > 0 and i < last:
			var curvature_r := local_curvature_radius(local_points[i - 1], p, local_points[i + 1])
			safe_radius = min(traj_radius, curvature_r * 0.9)
		ring_radii.append(safe_radius)
		
		var ring := PackedVector3Array()
		for s in sides:
			var angle := (TAU * s) / sides
			var offset : Vector3 = (right * cos(angle) + up * sin(angle)) * safe_radius
			ring.append(p + offset)
		rings.append(ring)
	
	for i in rings.size() - 1:
		var ring_a := rings[i]
		var ring_b := rings[i + 1]
		var alpha_a := 1.0 - float(i) / float(last)
		var alpha_b := 1.0 - float(i + 1) / float(last)
		
		for s in sides:
			var s_next := (s + 1) % sides
			
			var a0 := ring_a[s]
			var a1 := ring_a[s_next]
			var b0 := ring_b[s]
			var b1 := ring_b[s_next]
			
			st.set_color(Color(color, alpha_a)); st.add_vertex(a0)
			st.set_color(Color(color, alpha_b)); st.add_vertex(b0)
			st.set_color(Color(color, alpha_a)); st.add_vertex(a1)
			
			st.set_color(Color(color, alpha_a)); st.add_vertex(a1)
			st.set_color(Color(color, alpha_b)); st.add_vertex(b0)
			st.set_color(Color(color, alpha_b)); st.add_vertex(b1)
	st.generate_normals()
	return st.commit()

var curvature := Vector3.ZERO
var time_for_curvature := 1.0
var curvature_force := 1.0
var curve_elapsed := 0.0
var curve_ref_dir := Vector3.ZERO 

func apply_impulse(direction := Vector3.ZERO,\
 curve := Vector3.ZERO, curve_time := 1.0, curve_force := 1.0,
light_color := Color(1,1,1,1), trail_color := Color(0,0,0,1)) -> void:
	set_grab(false)
	current_grab_cooldown = grab_cooldown
	curve_elapsed = 0.0
	curvature = curve
	time_for_curvature = curve_time
	curvature_force = curve_force
	velocity += direction
	curve_ref_dir = velocity.normalized()
	trail_trail.color = trail_color
	if velocity.length() > 50:
		SB.play_audio("res://audio/ball_passing_by.wav", velocity.length(), self)

func local_curvature_radius(p0 := Vector3(), p1 := Vector3(), p2 := Vector3()) -> float:
	var a := p0.distance_to(p1)
	var b := p1.distance_to(p2)
	var c := p2.distance_to(p0)
	var s := (a + b + c) / 2.0
	var area_sq := s * (s - a) * (s - b) * (s - c)
	if area_sq <= 0.0001:
		return INF
	var area := sqrt(area_sq)
	return (a * b * c) / (4.0 * area)
