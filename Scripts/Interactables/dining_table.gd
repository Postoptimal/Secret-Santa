extends InteractableArea
class_name DiningTable

signal food_eaten(food: ItemResource)

@export var day_manager: DayManager
@export var hunger_manager: HungerManager
@export var sanity_manager: SanityManager

@export_group("Audio")
@export var eating_sound: AudioStream
@export var eating_volume_db: float = -10.0


func can_interact(inventory_node: Inventory) -> bool:
	if not super.can_interact(inventory_node):
		return false

	if inventory_node == null:
		return false

	if hunger_manager == null or sanity_manager == null:
		return false

	if day_manager == null or not day_manager.timer_running:
		return false

	var held_item := inventory_node.get_top_item()

	if held_item == null:
		return false

	return held_item.edible_by_sophia


func _on_interact(inventory_node: Inventory) -> void:
	var food_instance := inventory_node.take_top_instance()

	if food_instance == null:
		return

	var food := food_instance.definition

	hunger_manager.register_meal()
	var sanity_change := (
		GameBalance.get_active().cats.eating_cat_penalty
		if food.item_id == &"cooked_cat"
		else float(food.sanity_on_eating)
	)
	sanity_manager.change_sanity(sanity_change)

	if eating_sound != null:
		SfxPlayer.play(
			eating_sound,
			false,
			false,
			0.5,
			false,
			eating_volume_db
		)

	food_eaten.emit(food)

	print("Sophia ate: ", food.name)
