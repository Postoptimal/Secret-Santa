extends Area2D
class_name InteractableAreaPickup

@export_group("Sound Effects")
@export var pickup_sfx: AudioStream
@export var pickup_volume_db: float = -2.0

var _picked_up: bool = false
var misplaced_prose_id := ""
var misplaced_textbox: NarrativeTextbox


func _ready() -> void:
	set_collision_mask_value(1, false)
	set_collision_layer_value(1, false)
	set_collision_layer_value(GlobalVariables.pickup_layer_value, true)


func get_item_instance() -> ItemInstance:
	var item_node := get_parent() as ItemNode

	if item_node == null:
		return null

	return item_node.item_instance


func get_item_resource() -> ItemResource:
	var instance := get_item_instance()

	if instance == null:
		return null

	return instance.definition


func can_pick_up(inventory_node: Inventory) -> bool:
	return (
		not _picked_up
		and monitorable
		and inventory_node != null
		and (not misplaced_prose_id.is_empty() or inventory_node.can_hold(get_item_resource()))
	)


func set_misplaced_prose(prose_id: String, textbox: NarrativeTextbox) -> void:
	misplaced_prose_id = prose_id
	misplaced_textbox = textbox
	add_to_group(&"indicator_horror")


func clear_misplaced_prose() -> void:
	if misplaced_prose_id.is_empty():
		return

	misplaced_prose_id = ""
	misplaced_textbox = null
	remove_from_group(&"indicator_horror")


func do_interactable_interaction(inventory_node: Inventory) -> bool:
	if not can_pick_up(inventory_node):
		return false

	if not misplaced_prose_id.is_empty():
		if not is_instance_valid(misplaced_textbox):
			push_warning("Misplaced item: Textbox not assigned.")
			clear_misplaced_prose()
		elif misplaced_textbox.show_line(misplaced_prose_id):
			clear_misplaced_prose()
			return true
		elif not misplaced_textbox.is_available():
			return false
		else:
			# Missing CSV text must not make an essential tool inaccessible.
			push_warning("Misplaced item: Missing prose " + misplaced_prose_id)
			clear_misplaced_prose()

	return add_to_inventory(inventory_node)


func add_to_inventory(inventory_node: Inventory) -> bool:
	if not can_pick_up(inventory_node) or not misplaced_prose_id.is_empty():
		return false

	_picked_up = true

	if not inventory_node.add_item_instance(get_item_instance()):
		_picked_up = false
		return false

	SfxPlayer.play(
		pickup_sfx,
		false,
		false,
		0.5,
		false,
		pickup_volume_db
	)

	set_deferred("monitorable", false)
	get_parent().queue_free()

	return true
