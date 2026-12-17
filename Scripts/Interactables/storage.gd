
extends InteractableArea
class_name Storage

signal storage_changed

@export var storage_texture: Texture2D
@export var capacity: int = 12
@export var accepted_category: ItemResource.Category = ItemResource.Category.FOOD
@export var starting_items: Array[ItemResource] = []

@export_group("Fill Visuals")
@export var fill_hframes: int = 1
@export var fill_vframes: int = 1
@export var fill_row: int = 0
@export var fill_frame_sequence: PackedInt32Array = PackedInt32Array()

@export_group("Audio")
@export var deposit_sound: AudioStream
@export var retrieve_sound: AudioStream
@export var deposit_volume_db: float = -10.0
@export var retrieve_volume_db: float = -10.0

var stored_items: Array[ItemInstance] = []

@onready var sprite_2d: Sprite2D = $Sprite2D


func _ready() -> void:
	super._ready()

	if storage_texture != null:
		sprite_2d.texture = storage_texture

	sprite_2d.hframes = fill_hframes
	sprite_2d.vframes = fill_vframes

	storage_changed.connect(update_fill_visual)

	initialize_starting_items()


func update_fill_visual() -> void:
	if not fill_frame_sequence.is_empty():
		update_sequence_visual()
		return

	if fill_hframes <= 1:
		return

	sprite_2d.visible = not is_empty()

	if is_empty():
		return

	var level := get_item_count()

	if capacity > 0:
		level = ceili(
			float(get_item_count())
			/ float(capacity)
			* fill_hframes
		)

	sprite_2d.frame_coords = Vector2i(
		clampi(level - 1, 0, fill_hframes - 1),
		fill_row
	)


func update_sequence_visual() -> void:
	var count := get_item_count()
	var max_level := fill_frame_sequence.size() - 1
	var level := count

	if capacity > 0:
		level = ceili(
			float(count)
			/ float(capacity)
			* max_level
		)

	level = clampi(level, 0, max_level)

	var frame_index := fill_frame_sequence[level]

	if frame_index < 0:
		sprite_2d.hide()
		return

	sprite_2d.frame = clampi(
		frame_index,
		0,
		fill_hframes * fill_vframes - 1
	)

	sprite_2d.show()


func initialize_starting_items() -> void:
	for resource in starting_items:
		if resource == null:
			continue

		var instance := ItemInstance.new(resource)

		if not can_deposit(instance):
			push_warning("Invalid starting item in " + name)
			continue

		stored_items.append(instance)

	storage_changed.emit()


func is_full() -> bool:
	return capacity >= 0 and stored_items.size() >= capacity


func is_empty() -> bool:
	return stored_items.is_empty()


func get_item_count() -> int:
	return stored_items.size()


func can_deposit(instance: ItemInstance) -> bool:
	if instance == null:
		return false

	if is_full():
		return false

	return instance.definition.category == accepted_category


func can_interact(inventory_node: Inventory) -> bool:
	if not super.can_interact(inventory_node):
		return false

	if inventory_node == null:
		return false

	if inventory_node.is_empty():
		return can_retrieve(inventory_node)

	return can_deposit(inventory_node.get_top_instance())


func _on_interact(inventory_node: Inventory) -> void:
	if inventory_node.is_empty():
		retrieve(inventory_node)
	else:
		deposit(inventory_node)


func deposit(inventory_node: Inventory) -> bool:
	if inventory_node == null:
		return false

	var instance := inventory_node.get_top_instance()

	if not can_deposit(instance):
		return false

	instance = inventory_node.take_top_instance()
	instance.mark_moved()
	stored_items.append(instance)

	if deposit_sound != null:
		SfxPlayer.play(
			deposit_sound,
			false,
			false,
			0.5,
			false,
			deposit_volume_db
		)

	storage_changed.emit()

	print("Stored items: ", get_item_count())
	return true


func can_retrieve(inventory_node: Inventory) -> bool:
	if inventory_node == null or is_empty():
		return false

	if not inventory_node.is_empty():
		return false

	return inventory_node.can_hold(stored_items.back().definition)


func retrieve(inventory_node: Inventory) -> bool:
	if not can_retrieve(inventory_node):
		return false

	var instance: ItemInstance = stored_items.back()

	if not inventory_node.add_item_instance(instance):
		return false

	stored_items.pop_back()

	if retrieve_sound != null:
		SfxPlayer.play(
			retrieve_sound,
			false,
			false,
			0.5,
			false,
			retrieve_volume_db
		)

	storage_changed.emit()
	return true
