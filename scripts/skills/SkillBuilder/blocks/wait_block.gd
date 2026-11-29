class_name WaitBlock
extends SkillBuilderBlock

@export var secs := 1.0
@export var speed := 1.0

@warning_ignore("unused_parameter")
func run(parent : Player = null, target : Player = null) -> void:
	await SB.wait(secs)
