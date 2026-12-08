extends NPCAction
class_name NPCActionTakeItem

@export var item_id: StringName = &""


func run(npc: CharacterNPC) -> void:
	npc.take_item_from_player(item_id)
