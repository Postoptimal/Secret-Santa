extends InteractableArea
class_name Bed

signal player_slept(day: int)

@export var day_manager: DayManager
@export var warmth_manager: WarmthManager


func can_interact(inventory_node: Inventory) -> bool:
	if not super.can_interact(inventory_node):
		return false

	if day_manager == null or warmth_manager == null:
		return false

	return day_manager.timer_running


func _on_interact(_inventory_node: Inventory) -> void:
	day_manager.pause_timer()

	var completed_day := day_manager.current_day

	warmth_manager.apply_sleeping_penalty()

	player_slept.emit(completed_day)

	print("Sophia slept on day ", completed_day)

	if warmth_manager.get_warmth() <= 0.0:
		return

	day_manager.advance_day()
