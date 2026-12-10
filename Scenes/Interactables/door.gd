extends InteractableArea
class_name Door

signal door_used
signal door_unlocked

@export var destination: Marker2D
@export var day_manager: DayManager 

@export_group("Lock settings")
@export var locked: bool = false
@export var key_id: StringName = &""
@export var destination_location: WarmthManager.Location

func can_interact(inventory_node: Inventory) -> bool:
	if not super.can_interact(inventory_node):
		return false

	if inventory_node == null:
		return false

	if not is_instance_valid(destination):
		return false

	if not is_destination_available():
		return false

	if locked:
		if key_id == &"":
			return false

		return inventory_node.has_item_id(key_id)

	return true


func _on_interact(inventory_node: Inventory) -> void:
	var player := inventory_node.get_parent() as CharacterBody2D

	if player == null:
		return

	if locked:
		unlock()

	player.velocity = Vector2.ZERO
	player.global_position = destination.global_position
	
	var warmth_manager := player.get_node_or_null(
	"WarmthManager"
	) as WarmthManager

	if warmth_manager != null:
		warmth_manager.set_location(destination_location)

	door_used.emit()


func unlock() -> void:
	if not locked:
		return

	locked = false
	door_unlocked.emit()


func lock() -> void:
	locked = true



func is_destination_available() -> bool:
	if day_manager == null:
		return true

	var config := day_manager.get_day_config()

	if config == null:
		return true

	if config.isolated:
		return destination_location == WarmthManager.Location.COTTAGE

	return true
