extends NPCAction
class_name NPCActionGiveItem

@export var item: ItemResource


func run(npc: CharacterNPC) -> void:
	npc.give_item(item)
