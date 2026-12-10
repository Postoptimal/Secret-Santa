extends InteractableArea
class_name Typewriter

signal writing_performed(day: int)

@export var day_manager: DayManager

var last_written_day: int = -1


func has_written_today() -> bool:
	if day_manager == null:
		return false

	return last_written_day == day_manager.current_day


func can_interact(inventory_node: Inventory) -> bool:
	if not super.can_interact(inventory_node):
		return false

	if day_manager == null or inventory_node == null:
		return false

	if not day_manager.timer_running:
		return false

	if has_written_today():
		return false

	var total_cost := (
		GameBalance.get_active().activities.writing_time_deduction
		+ GameBalance.get_active().activities.writing_animation_duration
	)

	return day_manager.remaining_time >= total_cost


func _on_interact(inventory_node: Inventory) -> void:
	var player := inventory_node.get_parent()

	if not player.start_activity(&"writing"):
		return

	last_written_day = day_manager.current_day

	writing_performed.emit(last_written_day)

	day_manager.deduct_time(GameBalance.get_active().activities.writing_time_deduction)

	await get_tree().create_timer(
		GameBalance.get_active().activities.writing_animation_duration,
		false
	).timeout

	player.finish_activity()

	print("Writing completed on day ", last_written_day)
