extends Area2D
class_name InteractableArea

signal interacted(inventory_node: Inventory)

@export var enabled: bool = true
@export var required_item_id: StringName = &""

@export_group("Outline")
@export var outline_nodes: Array[Node2D] = []
@export var outline_tile_layer: TileMapLayer
@export var outline_tile_cells: Array[Vector2i] = []

func _ready() -> void:
	set_collision_mask_value(1, false)
	set_collision_layer_value(1, false)
	set_collision_layer_value(GlobalVariables.interactable_layer_value, true)


func can_interact(inventory_node: Inventory) -> bool:
	if not enabled:
		return false

	if required_item_id == &"":
		return true

	if inventory_node == null:
		return false

	return inventory_node.has_item_id(required_item_id)


func do_interactable_interaction(inventory_node: Inventory) -> bool:
	if not can_interact(inventory_node):
		return false
	_on_interact(inventory_node)
	interacted.emit(inventory_node)
	return true


func _on_interact(_inventory_node: Inventory) -> void:
	pass
