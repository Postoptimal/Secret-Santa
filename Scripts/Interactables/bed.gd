
extends InteractableArea
class_name Bed

signal player_slept(day: int)

@export var day_manager: DayManager


func can_interact(inventory_node: Inventory) -> bool:
	if not super.can_interact(inventory_node):
		return false

	if day_manager == null:
		return false

	return (
		day_manager.timer_running
		or day_manager.is_introduction
	)


func _on_interact(_inventory_node: Inventory) -> void:
	day_manager.pause_timer()

	player_slept.emit(day_manager.current_day)
