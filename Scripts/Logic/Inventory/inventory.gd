extends Node
class_name Inventory

signal inventory_changed
signal item_added(item_resource: ItemResource)
signal item_removed(item_resource: ItemResource)

@export var held_items_anchor: Node2D
@export var held_item_scale: Vector2 = Vector2.ONE
@export var held_item_gap: float = 0.0
@export var default_item_scene: PackedScene
@export var drop_parent: Node

@onready var statistic_list: StatisticList = $"../StatisticList"

var held_instances: Array[ItemInstance] = []
var _held_sprites: Array[Sprite2D] = []

# Compatibility with the existing inventory bar.
var held_items: Array[ItemResource]:
	get:
		var items: Array[ItemResource] = []
		for instance in held_instances:
			items.append(instance.definition)
		return items


func get_capacity() -> int:
	var size: Variant = statistic_list.get_value_of("inventorysize")
	if size == null:
		return 1
	return int(size)


func get_used_slots() -> int:
	var used := 0
	for instance in held_instances:
		used += instance.definition.slots_taken
	return used


func get_free_slots() -> int:
	return get_capacity() - get_used_slots()


func is_empty() -> bool:
	return held_instances.is_empty()


func can_hold(item_resource: ItemResource) -> bool:
	return item_resource != null and item_resource.slots_taken <= get_free_slots()


func has_item(item_resource: ItemResource) -> bool:
	return held_items.has(item_resource)


func get_top_instance() -> ItemInstance:
	if held_instances.is_empty():
		return null
	return held_instances.back()


func get_top_item() -> ItemResource:
	var instance := get_top_instance()
	if instance == null:
		return null
	return instance.definition


func add_item_to_inventory(item_resource: ItemResource) -> bool:
	if item_resource == null:
		return false

	return add_item_instance(ItemInstance.new(item_resource))


func add_item_instance(instance: ItemInstance) -> bool:
	if instance == null:
		return false

	if held_instances.has(instance):
		return false

	if not can_hold(instance.definition):
		return false

	instance.mark_moved()
	held_instances.append(instance)

	_refresh_held_visuals()
	item_added.emit(instance.definition)
	inventory_changed.emit()

	return true


func remove_item(item_resource: ItemResource) -> bool:
	for i in range(held_instances.size() - 1, -1, -1):
		if held_instances[i].definition == item_resource:
			return remove_item_instance(held_instances[i])

	return false


func remove_item_instance(instance: ItemInstance) -> bool:
	var index := held_instances.find(instance)

	if index == -1:
		return false

	held_instances.remove_at(index)

	_refresh_held_visuals()
	item_removed.emit(instance.definition)
	inventory_changed.emit()

	return true


func take_top_instance() -> ItemInstance:
	var instance := get_top_instance()

	if instance != null:
		remove_item_instance(instance)

	return instance


func take_top_item() -> ItemResource:
	var instance := take_top_instance()

	if instance == null:
		return null

	return instance.definition


func drop_top_item(drop_position: Vector2) -> bool:
	var instance := get_top_instance()

	if instance == null:
		return false

	var item := instance.definition

	var scene: PackedScene = item.world_scene \
		if item.world_scene != null else default_item_scene

	if scene == null:
		push_warning("Inventory: no world scene to drop '%s'" % item.name)
		return false

	var parent := _get_drop_parent()

	if parent == null:
		return false

	var dropped := scene.instantiate()

	if not dropped is ItemNode:
		push_warning("Inventory: dropped scene must use ItemNode.")
		dropped.free()
		return false

	instance.mark_moved()

	dropped.item_resource = item
	dropped.item_instance = instance

	parent.add_child(dropped)
	dropped.global_position = drop_position

	remove_item_instance(instance)

	return true


func _get_drop_parent() -> Node:
	if drop_parent != null:
		return drop_parent

	var character := get_parent()

	if character != null and character.get_parent() != null:
		return character.get_parent()

	return get_tree().current_scene


func _refresh_held_visuals() -> void:
	for sprite in _held_sprites:
		sprite.queue_free()

	_held_sprites.clear()

	if held_items_anchor == null:
		return

	var stack_height := 0.0

	for instance in held_instances:
		var item := instance.definition

		var sprite := Sprite2D.new()
		sprite.texture = item.texture
		ReadableItemTint.apply_to(sprite, item)
		sprite.scale = held_item_scale

		var item_height := 0.0

		if item.texture != null:
			item_height = item.texture.get_height() * absf(held_item_scale.y)

		sprite.position = Vector2(
			0.0,
			-stack_height - item_height / 2.0
		)

		stack_height += item_height + held_item_gap

		held_items_anchor.add_child(sprite)
		_held_sprites.append(sprite)

func has_item_id(item_id: StringName) -> bool:
	for instance in held_instances:
		if instance.definition.item_id == item_id:
			return true

	return false
