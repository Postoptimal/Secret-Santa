extends NPCAction
class_name NPCActionWait

@export var duration: float = 1.0


func run(npc: CharacterNPC) -> void:
	await npc.get_tree().create_timer(duration, false).timeout
