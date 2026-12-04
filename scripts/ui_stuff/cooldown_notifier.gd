extends PanelContainer
class_name CooldownNotifier

@export var player : Player
@export var skill_name: Label
@export var cooldown: Label
var skill_name_text: String:
	set(val):
		skill_name.text = val
var cooldown_text: String:
	set(val):
		cooldown.text = val
var current_cooldown := 2.0:
	set(val):
		current_cooldown = val
		if val <= 0:
			cooldown_text = '0'
		else:
			cooldown_text = str(val).pad_decimals(2)

func _process(delta: float) -> void:
	if player == null: return
	if player.mode != "player": return
	print(current_cooldown)
	current_cooldown -= delta
	if current_cooldown <= 0.0:
		$AnimationPlayer.play("disappear")
		await $AnimationPlayer.animation_finished
		queue_free()
