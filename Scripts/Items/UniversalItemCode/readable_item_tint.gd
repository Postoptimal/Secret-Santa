extends Node
class_name ReadableItemTint

# One small visual component, shared by world sprites, held sprites and UI slots.
var readable: ReadableItemResource
var day_manager: DayManager
var base_colour := Color.WHITE


static func apply_to(target: CanvasItem, item: ItemResource) -> void:
	var book := item as ReadableItemResource
	var tint := target.get_node_or_null("ReadableTint") as ReadableItemTint

	if tint == null:
		if book == null:
			return
		tint = ReadableItemTint.new()
		tint.name = "ReadableTint"
		tint.readable = book
		target.add_child(tint)
	else:
		tint.readable = book
		tint.refresh()


func _ready() -> void:
	base_colour = (get_parent() as CanvasItem).self_modulate
	_connect_to_day.call_deferred()


func _connect_to_day() -> void:
	day_manager = get_tree().get_first_node_in_group(&"day_manager") as DayManager
	if day_manager != null:
		day_manager.day_started.connect(_on_day_started)
	refresh()


func _on_day_started(_day: int) -> void:
	refresh()


func refresh() -> void:
	var target := get_parent() as CanvasItem
	if target == null:
		return

	var colour := Color.WHITE
	if readable != null and is_instance_valid(day_manager):
		colour = readable.get_display_tint(day_manager.current_day)
	target.self_modulate = base_colour * colour
