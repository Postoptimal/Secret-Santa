
extends InteractableArea
class_name Typewriter

signal writing_performed(day: int)
signal epilogue_novel_finished

@export var day_manager: DayManager
@export var fisherman_head: FishermanHead

@export_group("Audio")
@export var writing_sound: AudioStream
@export var writing_volume_db: float = -10.0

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

	if has_written_today():
		return false

	if day_manager.is_epilogue:
		return day_manager.get_world_stats().get_value_of(
			Stats.GAME_STATE
		) == Stats.GameState.PLAYING

	if not day_manager.timer_running:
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
	var finishing_novel: bool = day_manager.is_epilogue

	if not finishing_novel:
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

	var prose_shown: bool = await show_novel_excerpt(
		writing_day
	)

	for node in previous_process_modes:
		if is_instance_valid(node):
			node.process_mode = previous_process_modes[node]

	if is_instance_valid(player):
		player.finish_activity()

	if finishing_novel and prose_shown:
		last_written_day = writing_day
		epilogue_novel_finished.emit()


func show_novel_excerpt(day: int) -> bool:
	var narrative = get_tree().current_scene.get_node_or_null(
		"Textbox"
	)

	if narrative == null:
		push_warning("Typewriter: Textbox not found.")
		return false

	var prose_id: String

	if day_manager.is_epilogue:
		prose_id = "Ending_2"
	else:
		prose_id = "Novel_day_%d_1" % day

	if not narrative.show_line(prose_id):
		return false

	if writing_sound != null:
		SfxPlayer.play(
			writing_sound,
			false,
			false,
			0.5,
			false,
			writing_volume_db
		)

	await narrative.sequence_completed

	if writing_sound != null:
		SfxPlayer.stop_audio(writing_sound)

	return true
