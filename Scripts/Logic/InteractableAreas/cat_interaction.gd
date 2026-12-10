extends InteractableArea
class_name CatInteraction

signal cat_fed(food: ItemResource)

@onready var cat: Cat = get_parent() as Cat


func can_interact(inventory_node: Inventory) -> bool:
	if not super.can_interact(inventory_node):
		return false

	if cat == null or not cat.is_alive:
		return false

	if cat.is_being_petted:
		return false

	if cat.day_manager == null:
		return false

	if not cat.day_manager.timer_running:
		return false

	if inventory_node == null:
		return false

	if inventory_node.is_empty():
		return (
			cat.day_manager.remaining_time
			>= GameBalance.get_active().activities.petting_duration
		)

	var held_item := inventory_node.get_top_item()

	if held_item == null:
		return false

	return held_item.edible_by_cats


func _on_interact(inventory_node: Inventory) -> void:
	if inventory_node.is_empty():
		pet_cat(inventory_node)
	else:
		feed_cat(inventory_node)


func feed_cat(inventory_node: Inventory) -> void:
	var food_instance := inventory_node.take_top_instance()

	if food_instance == null:
		return

	if not cat.register_meal():
		inventory_node.add_item_instance(food_instance)
		return

	var food := food_instance.definition

	if cat.sanity_manager != null:
		cat.sanity_manager.change_sanity(
			food.sanity_on_feeding_cat
		)

	cat_fed.emit(food)

	print(cat.cat_id, " ate: ", food.name)


func pet_cat(inventory_node: Inventory) -> void:
	var player := inventory_node.get_parent()

	if not player.start_activity(&"petting"):
		return

	cat.is_being_petted = true
	cat.set_movement_enabled(false)

	await get_tree().create_timer(
		GameBalance.get_active().activities.petting_duration,
		false
	).timeout

	if cat.is_alive:
		cat.register_petting()
		cat.set_movement_enabled(true)

	cat.is_being_petted = false
	player.finish_activity()
