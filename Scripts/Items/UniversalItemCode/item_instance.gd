extends RefCounted
class_name ItemInstance

var definition: ItemResource

var has_ever_moved: bool = false
var moved_today: bool = false
var read_prose_ids: Array[String] = []


func _init(item_definition: ItemResource) -> void:
	definition = item_definition


func mark_moved() -> void:
	has_ever_moved = true
	moved_today = true


func reset_daily_state() -> void:
	moved_today = false


func mark_prose_read(ids: Array[String]) -> void:
	for id in ids:
		if id not in read_prose_ids:
			read_prose_ids.append(id)


func has_unread_prose(current_day: int) -> bool:
	var readable := definition as ReadableItemResource
	if readable == null:
		return false

	for id in readable.get_prose_ids(current_day):
		if id not in read_prose_ids:
			return true

	return false
