extends Area2D
class_name InteractableAreaPickup

@export_group("Sound Effects")
@export var pickup_sfx: AudioStream
@export var pickup_volume_db: float = -2.0

var _picked_up: bool = false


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
		and inventory_node.can_hold(get_item_resource())
	)


func do_interactable_interaction(inventory_node: Inventory) -> bool:
	return add_to_inventory(inventory_node)


func add_to_inventory(inventory_node: Inventory) -> bool:
	if not can_pick_up(inventory_node):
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
