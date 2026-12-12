extends Door
class_name BedroomDoor

@export var door_barrier: CollisionShape2D


func _ready() -> void:
	super._ready()

	if door_barrier != null:
		door_barrier.set_deferred("disabled", not locked)


func can_interact(inventory_node: Inventory) -> bool:
	if not enabled or not locked:
		return false

	if inventory_node == null:
		return false

	return inventory_node.has_item_id(key_id)


func can_play_blocked_feedback(inventory_node: Inventory) -> bool:
	if not enabled or not locked:
		return false

	if inventory_node == null:
		return false

	return not inventory_node.has_item_id(key_id)


func _on_interact(_inventory_node: Inventory) -> void:
	unlock()


func unlock() -> void:
	if not locked:
		return

	if door_barrier != null:
		door_barrier.set_deferred("disabled", true)

	super.unlock()


func lock() -> void:
	super.lock()

	if door_barrier != null:
		door_barrier.set_deferred("disabled", false)
