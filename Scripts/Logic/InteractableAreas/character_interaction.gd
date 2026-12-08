extends InteractableArea
class_name CharacterInteraction

@onready var character: CharacterNPC = get_parent() as CharacterNPC


func can_interact(inventory_node: Inventory) -> bool:
	if not super.can_interact(inventory_node):
		return false

	if character == null or not character.is_available():
		return false

	return _wants_held_item(inventory_node)


func _on_interact(inventory_node: Inventory) -> void:
	character.receive_item(inventory_node)


func _wants_held_item(inventory_node: Inventory) -> bool:
	if inventory_node == null or inventory_node.is_empty():
		return false

	return character.accepts_item(inventory_node.get_top_item())
