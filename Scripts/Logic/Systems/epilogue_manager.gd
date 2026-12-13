
extends Node
class_name EpilogueManager

@export var day_manager: DayManager
@export var day_transition: DayTransition
@export var sanity_manager: SanityManager
@export var warmth_manager: WarmthManager
@export var dynamic_horror_manager: DynamicHorrorManager

var epilogue_started: bool = false


func begin_epilogue() -> void:
	if epilogue_started:
		return

	epilogue_started = true

	day_transition.begin_from_black()

	day_manager.start_epilogue()

	clear_dynamic_horror()
	clear_horror_objects()
	restore_player_condition()

	SceneMusicManager.stop_music()

	await day_transition.show_date(
		day_manager.current_day
	)

	await day_transition.reveal()


func clear_dynamic_horror() -> void:
	if not is_instance_valid(dynamic_horror_manager):
		return

	dynamic_horror_manager.cancel_pending_event()
	dynamic_horror_manager.cancel_active_event()

	for event in dynamic_horror_manager.get_active_persistent_events():
		if is_instance_valid(event):
			dynamic_horror_manager.cancel_persistent_event(
				event.definition.event_id
			)


func clear_horror_objects() -> void:
	for node in get_tree().get_nodes_in_group(&"epilogue_horror"):
		if is_instance_valid(node):
			disable_horror_branch(node)


func disable_horror_branch(node: Node) -> void:
	if node is CanvasItem:
		node.hide()

	elif node is CanvasLayer:
		node.hide()

	if node is InteractableArea:
		node.enabled = false

	if node is Area2D:
		node.set_deferred("monitorable", false)
		node.set_deferred("monitoring", false)

	if node is CollisionShape2D:
		node.set_deferred("disabled", true)

	if node is Light2D:
		node.enabled = false

	if node is AudioStreamPlayer or node is AudioStreamPlayer2D:
		node.stop()

	node.process_mode = Node.PROCESS_MODE_DISABLED

	for child in node.get_children():
		disable_horror_branch(child)


func restore_player_condition() -> void:
	sanity_manager.set_sanity(
		sanity_manager.get_config().maximum_sanity
	)

	warmth_manager.set_warmth(
		warmth_manager.get_config().maximum_warmth
	)
