
extends InteractableArea
class_name Typewriter

signal writing_performed(day: int)

@export var day_manager: DayManager
@export var fisherman_head: FishermanHead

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

	if day_manager.current_day == 10:
		if fisherman_head == null:
			return false

		if not fisherman_head.has_been_examined:
			return false

	return day_manager.remaining_time > (
		GameBalance.get_active().activities.writing_time_deduction
	)


func _on_interact(inventory_node: Inventory) -> void:
	var player := inventory_node.get_parent()

	if not player.start_activity(&"writing"):
		return

	var writing_day: int = day_manager.current_day

	last_written_day = writing_day
	writing_performed.emit(writing_day)

	day_manager.deduct_time(
		GameBalance.get_active().activities.writing_time_deduction
	)

	if day_manager.current_day != writing_day \
		or not day_manager.timer_running:
		player.finish_activity()
		return

	var animation_nodes: Array[Node] = [
		player.get_node_or_null(
			"NodesToFlip/AnimatedSprite2D"
		),
		player.get_node_or_null(
			"CharacterBodyStateEngine/AnimationPlayer"
		),
		player.get_node_or_null(
			"CharacterBodyStateEngine/AnimationTree"
		)
	]

	var previous_process_modes: Dictionary = {}

	for node in animation_nodes:
		if node == null:
			continue

		previous_process_modes[node] = node.process_mode
		node.process_mode = Node.PROCESS_MODE_ALWAYS

	await show_novel_excerpt(writing_day)

	for node in previous_process_modes:
		if is_instance_valid(node):
			node.process_mode = previous_process_modes[node]

	if is_instance_valid(player):
		player.finish_activity()


func show_novel_excerpt(day: int) -> void:
	var narrative = get_tree().current_scene.get_node_or_null(
		"Textbox"
	)

	if narrative == null:
		push_warning("Typewriter: Textbox not found.")
		return

	var prose_id: String = "Novel_day_%d_1" % day

	if narrative.show_line(prose_id):
		await narrative.sequence_completed
