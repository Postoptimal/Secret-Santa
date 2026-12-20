
extends InteractableArea
class_name ResourceSource

signal resource_generated(item: ItemNode)

const ROTTEN_FISH: ItemResource = preload("res://Resources/Items/rotten_food.tres")

enum Availability {
	ALWAYS,
	UNTIL_LAKE_FROZEN,
	UNTIL_ISOLATION
}

@export var day_manager: DayManager
@export var availability: Availability = Availability.ALWAYS
@export var output_item: ItemResource
@export var output_parent: Node
@export var source_texture: Texture2D

@export_group("Activity")
@export var collection_animation: StringName = &"idle"
@export_range(0.0, 10.0, 0.1) var collection_duration: float = 2.0

@export_group("Audio")
@export var collection_sound: AudioStream
@export var collection_volume_db: float = -10.0

@onready var output_point: Marker2D = $OutputPoint
@onready var sprite_2d: Sprite2D = $Sprite2D

var last_generated_day: int = -1
var collecting: bool = false


func _ready() -> void:
	super._ready()

	if source_texture != null:
		sprite_2d.texture = source_texture


func can_interact(inventory_node: Inventory) -> bool:
	if not super.can_interact(inventory_node):
		return false

	if collecting:
		return false

	if inventory_node == null or output_item == null:
		return false

	if day_manager == null or not day_manager.timer_running:
		return false

	if not is_available():
		return false

	return get_output_scene(inventory_node) != null


func _on_interact(inventory_node: Inventory) -> void:
	if not can_interact(inventory_node):
		return

	var player = inventory_node.get_parent()

	if not player.start_activity(collection_animation):
		return

	collecting = true

	var collection_day: int = day_manager.current_day

	play_collection_sound()

	await get_tree().create_timer(
		collection_duration,
		false
	).timeout

	collecting = false

	if is_instance_valid(player):
		player.finish_activity()

	if day_manager.current_day != collection_day:
		return

	if not day_manager.timer_running:
		return

	if day_manager.get_world_stats().get_value_of(
		Stats.GAME_STATE
	) != Stats.GameState.PLAYING:
		return

	if is_instance_valid(inventory_node):
		generate_resource(inventory_node)


func get_output_scene(inventory_node: Inventory, resource: ItemResource = null) -> PackedScene:
	if resource == null:
		resource = output_item
	if resource.world_scene != null:
		return resource.world_scene

	return inventory_node.default_item_scene


func roll_output_item() -> ItemResource:
	if required_item_id == &"fishing_rod" and output_item != null and output_item.item_id == &"raw_fish":
		if randf() < GameBalance.get_active().rotten_fish_chance:
			return ROTTEN_FISH
	return output_item


func generate_resource(inventory_node: Inventory) -> bool:
	if not can_interact(inventory_node):
		return false

	var resource := roll_output_item()
	var scene := get_output_scene(inventory_node, resource)
	if scene == null:
		return false
	var spawned := scene.instantiate()

	if not spawned is ItemNode:
		spawned.free()
		push_warning("ResourceSource: Invalid item scene.")
		return false

	var item := spawned as ItemNode
	item.item_resource = resource
	item.item_instance = ItemInstance.new(resource)
	item.item_instance.mark_moved()

	var parent := output_parent

	if parent == null:
		parent = get_tree().current_scene

	parent.add_child(item)
	item.global_position = output_point.global_position

	if day_manager != null:
		last_generated_day = day_manager.current_day

	resource_generated.emit(item)

	return true


func play_collection_sound() -> void:
	if collection_sound == null:
		return

	SfxPlayer.play(
		collection_sound,
		false,
		false,
		0.5,
		false,
		collection_volume_db
	)


func has_generated_today() -> bool:
	if day_manager == null:
		return false

	return last_generated_day == day_manager.current_day


func is_available() -> bool:
	if availability == Availability.ALWAYS:
		return true

	if day_manager == null:
		return false

	var config := day_manager.get_day_config()

	if config == null:
		return false

	match availability:
		Availability.UNTIL_LAKE_FROZEN:
			return not config.lake_frozen

		Availability.UNTIL_ISOLATION:
			return not config.isolated

	return true
