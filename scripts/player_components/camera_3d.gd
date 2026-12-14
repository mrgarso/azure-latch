extends Camera3D

@export var sens : float:
	set(value):
		UsP.sens = value
	get:
		return UsP.sens
@export var initial_spring_distance := 10.0
@export var spring_current: SpringArm3D
@export var spring_ball: SpringArm3D
@export var spring_front: SpringArm3D
@export var shoulder: Node3D
@export var player: Player
@export var min_zoom := 2.0
@export var max_zoom := 30.0
@onready var field : Field = get_tree().current_scene
var desired_fov := 75.0
var fov_changers :Array[float] = []
var mouse_mode := Input.mouse_mode
var mouse_motion := Vector2()
var looking_at_ball := false:
	set(val):
		looking_at_ball = val
		if val:
			spring_front.rotation = spring_current.rotation
		else:
			spring_current.rotation = Vector3()
			player.rotation = Vector3(0,0,0)

func _physics_process(delta: float) -> void:
	if !player.is_playable(): return
	spring_ball.look_at(field.match_ball.global_position)
	#if Input.is_action_pressed("m2") and !player.ball and !player.using_move:
	#	
	#	spring_current.rotation = lerp(spring_front.rotation, spring_ball.rotation, 0.125)
	#	player.rotation = lerp(spring_front.rotation, spring_ball.rotation, 0.125)
	#	player.rotation *= Vector3(0,1,0)
	#	looking_at_ball = true
	#elif looking_at_ball:
	#	looking_at_ball = false
	if Input.is_action_just_pressed("shift") and player.can_move:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _ready() -> void:
	current = player.is_playable()
	spring_current.spring_length = initial_spring_distance

func invert_shift_lock():
	if !player.is_playable(): return
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		

func _input(event: InputEvent) -> void:
	if !player.is_playable(): return
	if Input.is_action_just_pressed("wheel_up"):
		spring_current.spring_length = max(min_zoom, spring_current.spring_length - 1)
	if Input.is_action_just_pressed("wheel_down"):
		spring_current.spring_length = min(max_zoom, spring_current.spring_length + 1)
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and !looking_at_ball:
		mouse_motion = event.relative
		spring_current.rotation.x = clamp(spring_current.rotation.x - (event.relative.y * sens), -PI/2, PI/2)
		player.rotation.y -= (event.relative.x * sens)
