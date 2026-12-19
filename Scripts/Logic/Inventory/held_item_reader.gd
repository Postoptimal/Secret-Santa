extends Node
class_name HeldItemReader

signal document_read(item: ReadableItemResource)

@export var day_manager: DayManager
@onready var inventory: Inventory = get_parent() as Inventory


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo() or not event.is_action_pressed("read_held_item", false, true):
		return
	if read_held_item():
		get_viewport().set_input_as_handled()


func read_held_item() -> bool:
	if inventory == null or day_manager == null or get_tree().paused:
		return false
	if day_manager.is_introduction or day_manager.game_state != Stats.GameState.PLAYING:
		return false
	if inventory.get_parent().get("activity_active") == true:
		return false
	if inventory.statistic_list.get_value_of("canmove") != true:
		return false

	var instance := inventory.get_top_instance()
	if instance == null:
		return false
	var item := instance.definition as ReadableItemResource
	if item == null:
		return false

	var narrative = get_tree().current_scene.get_node_or_null("Textbox")
	var prose_ids := item.get_prose_ids(day_manager.current_day)
	if narrative == null or prose_ids.is_empty():
		return false

	if not narrative.show_document(prose_ids, item.document_title, item.document_columns):
		return false

	instance.mark_prose_read(prose_ids)
	document_read.emit(item)
	return true
