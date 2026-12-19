extends InteractableArea
class_name Stove

signal food_cooked

@export var day_manager: DayManager
@export var cooked_food: ItemResource

@export_group("Audio")
@export var cooking_sound: AudioStream
@export var cooking_volume_db: float = -10.0

@onready var steam := get_node_or_null("Steam") as CPUParticles2D

func can_interact(inventory_node: Inventory) -> bool:
	if not super.can_interact(inventory_node):
		return false

	if inventory_node == null:
		return false

	if day_manager == null or not day_manager.timer_running:
		return false

	return get_cooked_result(inventory_node.get_top_item()) != null


func get_cooked_result(raw_food: ItemResource) -> ItemResource:
	if raw_food == null or not raw_food.can_be_cooked:
		return null

	return raw_food.cooked_result if raw_food.cooked_result != null else cooked_food


func _on_interact(inventory_node: Inventory) -> void:
	var result := get_cooked_result(inventory_node.get_top_item())
	if result == null:
		return

	var raw_food := inventory_node.take_top_instance()

	if raw_food == null:
		return

	if not inventory_node.add_item_to_inventory(result):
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
	
	if is_instance_valid(steam):
		steam.restart()
		steam.emitting = true
		
	var warmth_manager := inventory_node.get_parent().get_node_or_null(
		"WarmthManager"
	) as WarmthManager

	if warmth_manager != null:
		warmth_manager.change_warmth(
			warmth_manager.get_config().cooking_warmth_gain
		)
	food_cooked.emit()

	print("Cooked: ", result.name)
