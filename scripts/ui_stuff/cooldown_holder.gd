extends VBoxContainer
class_name CooldownHolder

@export var cooldown_notifier: PackedScene
var cooldowns : PackedStringArray = []

func add_cooldown(cool_name := "", init_value := 0.0) -> void:
	cooldowns.append(cool_name)
	var cool :CooldownNotifier= cooldown_notifier.instantiate()
	cool.name = cool_name + " cooldown"
	cool.skill_name_text = cool_name
	cool.current_cooldown = init_value
	cool.player = $"../.."
	add_child(cool)
	await get_tree().create_timer(init_value).timeout
	cooldowns.erase(cool_name)
