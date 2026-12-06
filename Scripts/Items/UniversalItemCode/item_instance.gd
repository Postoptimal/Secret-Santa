extends RefCounted
class_name ItemInstance

var definition: ItemResource

var has_ever_moved: bool = false
var moved_today: bool = false


func _init(item_definition: ItemResource) -> void:
	definition = item_definition


func mark_moved() -> void:
	has_ever_moved = true
	moved_today = true


func reset_daily_state() -> void:
	moved_today = false
