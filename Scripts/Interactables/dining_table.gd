extends InteractableArea
class_name DiningTable

signal food_eaten(food: ItemResource)

@export var day_manager: DayManager
@export var hunger_manager: HungerManager
@export var sanity_manager: SanityManager
@export var fisherman: Fisherman

@export_group("Audio")
@export var eating_sound: AudioStream
@export var eating_volume_db: float = -10.0
@export var sitting_z_index := -1

@onready var steam := get_node_or_null("Steam") as CPUParticles2D
@onready var sophia_meal: Sprite2D = $SophiaMeal
@onready var branko_meal: Sprite2D = $BrankoMeal
@onready var branko_steam := get_node_or_null("BrankoSteam") as CPUParticles2D
@onready var sophia_seat := get_node_or_null("SophiaSeat") as Marker2D

var eating_player: Node


func _ready() -> void:
	super._ready()

	sophia_meal.hide()
	branko_meal.hide()


func _process(_delta: float) -> void:
	var eating = (
		is_instance_valid(eating_player)
		and eating_player.get("activity_active") == true
		and eating_player.get("activity_animation") == &"eating"
	)

	sophia_meal.visible = eating
	branko_meal.visible = eating and is_branko_at_table()
	
	if is_instance_valid(branko_steam):
		branko_steam.visible = branko_meal.visible


func is_branko_at_table() -> bool:
	return (
		is_instance_valid(fisherman)
		and fisherman.is_visible_in_tree()
		and fisherman.get_state_name() == &"sitting"
	)

func play_meal_steam(particles: CPUParticles2D) -> void:
	if is_instance_valid(particles):
		particles.show()
		particles.restart()
		particles.emitting = true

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

	return held_item != null and held_item.edible_by_sophia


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

	SfxPlayer.play(
		eating_sound,
		false,
		false,
		0.5,
		false,
		eating_volume_db
	)

	eating_player = inventory_node.get_parent()

	sophia_meal.texture = food.texture
	sophia_meal.show()

	branko_meal.visible = is_branko_at_table()

	if branko_meal.visible:
		play_meal_steam(branko_steam)

	if food.item_id in [&"cooked_fish", &"cooked_cat", &"cooked_pigeon", &"cooked_deer"]:
		apply_warm_food_effects()

	food_eaten.emit(food)

	if branko_meal.visible and day_manager.is_night:
		if not fisherman.get_regular_dialogue_id().is_empty():
			fisherman.call_deferred("talk", true)


func apply_warm_food_effects() -> void:
	play_meal_steam(steam)

	var warmth_manager := eating_player.get_node_or_null(
		"WarmthManager"
	) as WarmthManager

	if warmth_manager != null:
		warmth_manager.change_warmth(
			warmth_manager.get_config().cooked_food_warmth_gain
		)

func play_eating_activity(player, duration: float) -> void:
	var eating_with_branko := (
		is_instance_valid(fisherman)
		and fisherman.is_visible_in_tree()
		and fisherman.get_state_name() == &"sitting"
	)

	if not eating_with_branko:
		duration += 2.0

	if not is_instance_valid(sophia_seat):
		await player.play_timed_activity(&"eating", duration)
		return

	var previous_position: Vector2 = player.global_position
	var previous_z_index: int = player.z_index
	var seated_position := sophia_seat.global_position

	player.global_position = seated_position
	player.z_index = sitting_z_index

	await player.play_timed_activity(&"eating", duration)

	if not is_instance_valid(player):
		return

	if player.global_position.is_equal_approx(seated_position):
		player.global_position = previous_position

	player.z_index = previous_z_index
