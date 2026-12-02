extends Resource
class_name DummyBehaviours

@export var preset_name := ""
@export var elements :Array[SkillBuilderBlock]= []
var own_parent : Player = null

func run(parent : Player = null, target : Player = null) -> void:
	own_parent = parent
	while own_parent.stun_time > 0.0: await SB.wait(0.01)
	for i in elements:
		await i.run(parent)
	own_parent.dummy_behaving = false
