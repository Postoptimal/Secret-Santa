extends Node
class_name HeldItemReader

signal document_read(item: ReadableItemResource)

@export var day_manager: DayManager

@onready var inventory: Inventory = get_parent() as Inventory


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("read_held_item", false, true):
		return

	if event.is_echo():
		return

	if read_held_item():
		get_viewport().set_input_as_handled()


func read_held_item() -> bool:
	if inventory == null or day_manager == null:
		return false

	if day_manager.is_introduction:
		return false

	if get_tree().paused:
		return false

	if day_manager.get_world_stats().get_value_of(
		Stats.GAME_STATE
	) != Stats.GameState.PLAYING:
		return false

	var player := inventory.get_parent()

	if player.get("activity_active") == true:
		return false

	if inventory.statistic_list.get_value_of("canmove") != true:
		return false

	var item := inventory.get_top_item() as ReadableItemResource

	if item == null:
		return false

	var narrative = get_tree().current_scene.get_node_or_null(
		"Textbox"
	)

	if narrative == null:
		return false

	var prose_ids := item.get_prose_ids(day_manager.current_day)

	if prose_ids.is_empty():
		return false

	var opened: bool = narrative.show_document(
		prose_ids,
		item.document_title,
		item.document_columns
	)

	if opened:
		document_read.emit(item)

	return opened
