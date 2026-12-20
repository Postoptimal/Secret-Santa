extends Node
class_name Inventory

signal inventory_changed
signal item_added(item_resource: ItemResource)
signal item_removed(item_resource: ItemResource)

@export var default_item_scene: PackedScene
@export var drop_parent: Node

@onready var statistic_list: StatisticList = $"../StatisticList"

var held_instances: Array[ItemInstance] = []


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

	item_added.emit(instance.definition)
	inventory_changed.emit()

	return true


func remove_item_instance(instance: ItemInstance) -> bool:
	var index := held_instances.find(instance)

	if index == -1:
		return false

	held_instances.remove_at(index)

	item_removed.emit(instance.definition)
	inventory_changed.emit()

	return true


func take_top_instance() -> ItemInstance:
	var instance := get_top_instance()

	if instance != null:
		remove_item_instance(instance)

	return instance


func drop_top_item(
	drop_position: Vector2,
	drop_z_index: int = 0
) -> bool:
	var instance := get_top_instance()

	if instance == null:
		return false

	var item := instance.definition

	var scene: PackedScene = (
		item.world_scene
		if item.world_scene != null
		else default_item_scene
	)

	if scene == null:
		push_warning(
			"Inventory: no world scene to drop '%s'" % item.name
		)
		return false

	var parent := _get_drop_parent()

	if parent == null:
		return false

	var spawned := scene.instantiate()
	var dropped := spawned as ItemNode

	if dropped == null:
		spawned.free()
		push_warning("Inventory: dropped scene must use ItemNode.")
		return false

	instance.mark_moved()

	dropped.item_resource = item
	dropped.item_instance = instance

	dropped.z_as_relative = false
	dropped.z_index = drop_z_index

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


func has_item_id(item_id: StringName) -> bool:
	for instance in held_instances:
		if instance.definition.item_id == item_id:
			return true

	return false
