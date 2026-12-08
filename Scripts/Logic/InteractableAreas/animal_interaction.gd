extends InteractableArea
class_name AnimalInteraction

signal animal_fed(food: ItemResource)

@onready var animal: Animal = get_parent() as Animal


func can_interact(inventory_node: Inventory) -> bool:
	if not super.can_interact(inventory_node):
		return false

	if animal == null or not animal.is_available():
		return false

	if animal.is_being_petted:
		return false

	if animal.day_manager == null:
		return false

	if not animal.day_manager.timer_running:
		return false

	if inventory_node == null:
		return false

	if inventory_node.is_empty():
		return (
			animal.can_be_petted
			and animal.day_manager.remaining_time >= animal.petting_duration
		)

	return animal.can_eat(inventory_node.get_top_item())


func _on_interact(inventory_node: Inventory) -> void:
	if inventory_node.is_empty():
		pet_animal(inventory_node)
	else:
		feed_animal(inventory_node)


func feed_animal(inventory_node: Inventory) -> void:
	var food_instance := inventory_node.take_top_instance()

	if food_instance == null:
		return

	var food := food_instance.definition

	if not animal.register_meal(food):
		inventory_node.add_item_instance(food_instance)
		return

	if animal.sanity_manager != null:
		animal.sanity_manager.change_sanity(food.sanity_on_feeding_cat)

	animal_fed.emit(food)

	print(animal.npc_id, " ate: ", food.name)


func pet_animal(inventory_node: Inventory) -> void:
	var player := inventory_node.get_parent() as Actor

	if player == null or not player.start_activity(&"petting"):
		return

	animal.is_being_petted = true
	animal.set_movement_enabled(false)

	await get_tree().create_timer(animal.petting_duration, false).timeout

	if animal.is_alive:
		animal.register_petting()
		animal.set_movement_enabled(true)

	animal.is_being_petted = false
	player.finish_activity()
