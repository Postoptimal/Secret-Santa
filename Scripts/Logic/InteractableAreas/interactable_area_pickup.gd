extends Area2D
class_name InteractableAreaPickup

func _ready() -> void:
	set_collision_mask_value(1, false)
	set_collision_layer_value(1, false)
	set_collision_layer_value(GlobalVariables.pickup_layer_value, true)


func get_item_resource() -> ItemResource:
	return get_parent().item_resource as ItemResource


func can_pick_up(inventory_node: Inventory) -> bool:
	return monitorable and inventory_node != null and inventory_node.can_hold(get_item_resource())


func do_interactable_interaction(inventory_node: Inventory) -> bool:
	return add_to_inventory(inventory_node)


func add_to_inventory(inventory_node: Inventory) -> bool:
	if not can_pick_up(inventory_node):
		return false
	if not inventory_node.add_item_to_inventory(get_item_resource()):
		return false
	set_deferred("monitorable", false)
	get_parent().queue_free()
	return true
