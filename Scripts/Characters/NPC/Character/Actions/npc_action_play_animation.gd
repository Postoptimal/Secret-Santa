extends NPCAction
class_name NPCActionPlayAnimation

@export var animation: StringName = &"idle"
@export var duration: float = 1.0


func run(npc: CharacterNPC) -> void:
	if not npc.start_activity(animation):
		return

	await npc.get_tree().create_timer(duration, false).timeout

	npc.finish_activity()
