extends CharacterBody3D
class_name Player

@export_enum("player", "dummy") var mode := "player"
@export_enum("cf","gk") var role := "cf"
@export var no_cooldown := false
@export var dummy_behaviours :Array[DummyBehaviours]= []
##this is the time the player has to take for it to change from grounded mode to air mode
@export var air_time := 0.25
@export var team := ""
@export var speed := 20.0
@export var speed_on_ball := 13.5
@export var speed_while_shooting := 2.5
@export var accel := 10.0
@export var frict := 10.0
@export var jump_speed := 35.0
@export var gravity := 160.0
@export var header_reset_time := 1.25
@export var ball_holder: Node3D
@export var model: Model
@export var spring_arm_3d: SpringArm3D
@export var grab_ball_area: GrabBallArea
@export var fps_label: Label
@export var moves: Movement
@export var ui: Ui
@export var console_manager: CanvasLayer
@export var screen_effects: CanvasLayer
@export var pause_menu: PauseMenu
@export var cooldown_holder: CooldownHolder
@export var own_time_scale := 1.0
@export var camera_3d: Camera3D

var is_on_ground := true
var stun_time := 0.0
var current_air_time := 0.0
var dummy_behaving := false
var ball_to_follow :Ball= null
var ball :Ball= null:
	set(value):
		grab_ball_area.ball = value
		ball = value
		if value != null:
			ball.current_owner = self
			if !shooting:
				current_speed = speed_on_ball
		else:
			current_speed = speed
var can_grab_ball := true:
	set(value):
		grab_ball_area.can_grab = value
		can_grab_ball = value
var can_move := true:
	set(value):
		can_move = value
		direction = Vector2.ZERO
var current_gravity := 0.0
var current_speed := 0.0
var using_move := false
var shooting := false:
	set(value):
		if value:
			current_speed = speed_while_shooting
var iframes := false
var true_iframes := false
var dribbling := false
var direction := Vector2.ZERO
var forw := Vector3.ZERO
var sides := Vector3.ZERO
var up := Vector3.ZERO
var movement := Vector3.ZERO
var impulses: Array[Impulse] = []
var anim_to_velocity_scaler := 0.125
var header_count := 0:
	set(val):
		if val != 0:
			current_header_reset_time = header_reset_time
		header_count = val
	get():
		if current_header_reset_time <= 0.0:
			header_count = 0
		return header_count
var current_header_reset_time := 0.0:
	set(val):
		if val <= 0:
			header_count = 0
		current_header_reset_time = val
var bruno_on_the_field := false
var on_pause_menu := false
var on_console := false

const DEFAULT_ANIMS := ["Run", "reset"]

func _ready() -> void:
	current_gravity = gravity
	current_speed = speed

func _physics_process(delta: float) -> void:
	delta *= own_time_scale
	if !dummy_behaving and mode == "dummy":
		dummy_behaving = true
		for i in dummy_behaviours:
			i.run(self)
	elif is_playable():
		setup_visibility(true)
	
	current_header_reset_time -= delta
	
	fps_label.text = "fps = " + str(Online.ping_ms)
	forw = transform.basis.z
	sides = transform.basis.x
	up = transform.basis.y
	
	var impulse_sum := Vector3.ZERO
	var override_impulse_sum := Vector3.ZERO
	for imp in impulses.filter(func(i): return !i.override):
		impulse_sum += imp.vec
	for imp in impulses.filter(func(i): return i.override):
		override_impulse_sum += imp.vec
	 
	direction = Vector2.ZERO
	if stun_time <= 0.0: handle_input(impulse_sum, override_impulse_sum)
	direction += (Vector2(override_impulse_sum.x, override_impulse_sum.z))
	
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and is_playable():
		model.rotation.y = -PI
	elif stun_time <= 0.0:
		var flat_vel := Vector3(velocity.x, 0.0, velocity.z)
		if flat_vel.length() > 0.1:
			var target_angle := atan2(flat_vel.x, flat_vel.z)
			model.rotation.y = lerp_angle(model.rotation.y, target_angle, 10.0 * delta)
	
	movement = (((direction.x * sides) + (direction.y * forw)) * current_speed)
	
	if direction:
		velocity.x = lerp(velocity.x, movement.x, delta * accel)
		velocity.z = lerp(velocity.z, movement.z, delta * accel)
	else:
		velocity.x = lerp(velocity.x, 0.0, delta * frict)
		velocity.z = lerp(velocity.z, 0.0, delta * frict)
	var ap := model.animation_player
	var custom_playing := ( (ap.is_playing()) and (ap.current_animation not in DEFAULT_ANIMS) )
	if !custom_playing:
		if direction:
			ap.play("Run", 0.1, velocity.length() * anim_to_velocity_scaler)
		else:
			ap.play("reset", 0.1)
	
	if impulse_sum.y:
		velocity.y = lerp(velocity.y, impulse_sum.y * current_speed, delta * accel)
	
	if override_impulse_sum.y:
		velocity.y = lerp(velocity.y, override_impulse_sum.y * current_speed, delta * accel)
	
	if !is_on_floor():
		velocity.y -= active_gravity() * delta * own_time_scale
		if current_air_time < air_time:
			current_air_time += delta
		else:
			is_on_ground = false
			current_air_time = 0.0
	else:
		is_on_ground = true
	
	if stun_time > 0.0: stun_time -= delta
	move_and_slide()

func active_gravity() -> float:
	for i in range(impulses.size() - 1, -1, -1):
		if not is_equal_approx(impulses[i].gravity, 1.0):
			return gravity * impulses[i].gravity
	return gravity

func is_playable() -> bool:
	return mode == "player" and is_multiplayer_authority()

func handle_input(impulse_sum: Vector3, override_impulse_sum: Vector3) -> void:
	if using_move:
		direction = Vector2(impulse_sum.x, impulse_sum.z)
	elif can_move and stun_time <= 0.0 and is_playable():
		direction = Input.get_vector("a", "d", "w", "s") * own_time_scale
		if is_on_floor() and Input.is_action_pressed("space"):
			jump()

func jump() -> void:
	velocity.y = jump_speed * own_time_scale

func _unhandled_key_input(event: InputEvent) -> void:
	if is_playable():
		pause()
	if true in [on_pause_menu, on_console]:
		can_move = false
	else:
		can_move = true

func tackle(reset_pos := false, tack := false, side := "none") -> void:
	await moves.tackle_and_dash(reset_pos, tack, side)

func dribbled() -> void:
	SB.play_anim(self, "ragdolled", true)
	stun_time += 3.0

func tackled(perpetrator : Player = null, ragdoll := 10.0, bypass := false) -> void:
	if iframes:
		return
	if true_iframes and !bypass:
		return
	if dribbling and !bypass:
		iframes = true
		if perpetrator: 
			var away := perpetrator.global_position.direction_to(global_position)
			var push := global_transform.basis * away
			perpetrator.dribbled()
			SB.velocity(self, true, push * 0.025, 0.5, 0.92, 1.0, true) 
			
		SB.play_audio("res://audio/sandevistan1.wav", 120.0, self)
		SB.screen_flash(self)
		await SB.wait(0.5)
		iframes = false
	else:
		stun_time += 1.0
		SB.fov_change(self, 120, 90, 0.1)
		if perpetrator:
			perpetrator.ball = ball
			var away := perpetrator.global_position.direction_to(global_position)
			var push := global_transform.basis.inverse() * away
			SB.velocity(self, true, push * ragdoll, 0.5, 0.92, 1.0, true)
		else:
			SB.velocity(self, true, Vector3(0,0,ragdoll), 0.5, 0.92, 1.0, true)
		ball = null
		SB.fov_change(self, 90, 75, 0.2)
		await get_tree().physics_frame

func setup_visibility(_visible : bool) -> void:
	ui.visible = _visible
	console_manager.visible = _visible
	screen_effects.visible = _visible

func check_conditions(cond : String) -> bool:
	match cond:
		"on_ball": return (ball != null)
		"off_ball": return not (ball != null)
		"ally_possesion": return false
		"enemy_possesion": return false
		"last_owner_of_ball": return false
		"on_ground": return is_on_floor()
		"on_air": return not is_on_floor()
		"mid_skill": return using_move
		_: return false

func pause(force := false):
	if (Input.is_action_just_pressed("esc") or force) and !on_console:
		on_pause_menu = !on_pause_menu
		can_move = !on_pause_menu
		if on_pause_menu:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			if pause_menu.main_menu_focused:
				pause_menu.make_visible(pause_menu)
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			pause_menu.make_visible(null, pause_menu)

func goal_behaviour():
	SB.screen_flash(self)
