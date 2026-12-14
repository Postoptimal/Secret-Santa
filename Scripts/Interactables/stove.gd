
extends InteractableArea
class_name Stove

signal food_cooked

@export var day_manager: DayManager
@export var cooked_food: ItemResource

@export_group("Audio")
@export var cooking_sound: AudioStream
@export var cooking_volume_db: float = -10.0


func can_interact(inventory_node: Inventory) -> bool:
	if not super.can_interact(inventory_node):
		return false

	if inventory_node == null or cooked_food == null:
		return false

	if day_manager == null or not day_manager.timer_running:
		return false

	var held_item := inventory_node.get_top_item()

	if held_item == null:
		return false

	return held_item.can_be_cooked


func _on_interact(inventory_node: Inventory) -> void:
	var raw_food := inventory_node.take_top_instance()

	if raw_food == null:
		return

	if not inventory_node.add_item_to_inventory(cooked_food):
		inventory_node.add_item_instance(raw_food)
		return

	if cooking_sound != null:
		SfxPlayer.play(
			cooking_sound,
			false,
			false,
			0.5,
			false,
			cooking_volume_db
		)

	food_cooked.emit()

	print("Cooked: ", cooked_food.name)
