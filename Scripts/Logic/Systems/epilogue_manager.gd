
extends Node
class_name EpilogueManager

@export var day_manager: DayManager
@export var day_transition: DayTransition
@export var sanity_manager: SanityManager
@export var warmth_manager: WarmthManager
@export var dynamic_horror_manager: DynamicHorrorManager
@export var typewriter: Typewriter

var epilogue_started: bool = false
var epilogue_completed: bool = false


func _ready() -> void:
	if not is_instance_valid(typewriter):
		typewriter = get_node_or_null(
			"../../World/Items/Typewriter"
		) as Typewriter

	if not is_instance_valid(typewriter):
		push_error("EpilogueManager: Typewriter not found.")
		return

	typewriter.epilogue_novel_finished.connect(
		complete_epilogue
	)


func begin_epilogue() -> void:
	if epilogue_started:
		return

	epilogue_started = true

	day_transition.begin_from_black()

	day_manager.start_epilogue()

	clear_dynamic_horror()
	clear_horror_objects()
	restore_player_condition()
	restrict_survival_interactions()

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


func restrict_survival_interactions() -> void:
	var world := get_tree().current_scene.get_node_or_null(
		"World"
	)

	if world == null:
		return

	for node in world.find_children("*", "", true, false):
		if not node is InteractableArea:
			continue

		if node is Typewriter:
			continue

		if node is ResponsibilityNote:
			continue

		if node is Door:
			continue

		if node is CatInteraction:
			continue

		node.enabled = false


func complete_epilogue() -> void:
	if not epilogue_started or epilogue_completed:
		return

	if not day_manager.is_epilogue:
		return

	epilogue_completed = true

	day_manager.pause_timer()

	day_manager.get_world_stats().set_value_of(
		Stats.GAME_STATE,
		Stats.GameState.WON
	)

	await day_transition.fade_to_black()

	SceneManager.go("win_screen", 0.0)
