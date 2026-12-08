extends NPCAction
class_name NPCActionWalkTo

@export var target_group: StringName = &""
@export var target_position: Vector2 = Vector2.ZERO
@export var relative_to_home: bool = false


func run(npc: CharacterNPC) -> void:
	if not npc.walk_to(get_target(npc)):
		return

	await npc.walk_finished


func get_target(npc: CharacterNPC) -> Vector2:
	if target_group != &"":
		var target := npc.get_tree().get_first_node_in_group(target_group) as Node2D

		if target != null:
			return target.global_position

		push_warning("NPCActionWalkTo: nothing in group '%s'" % target_group)

	if relative_to_home:
		return npc.home_position + target_position

	return target_position
