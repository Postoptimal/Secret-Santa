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

var held_items: Array[ItemResource] = []
var _held_sprites: Array[Sprite2D] = []


func get_capacity() -> int:
	var size: Variant = statistic_list.get_value_of("inventorysize")
	if size == null:
		return 2
	return int(size)


func get_used_slots() -> int:
	var used := 0
	for item in held_items:
		used += item.slots_taken
	return used


func get_free_slots() -> int:
	return get_capacity() - get_used_slots()


func is_empty() -> bool:
	return held_items.is_empty()


func can_hold(item_resource: ItemResource) -> bool:
	return item_resource != null and item_resource.slots_taken <= get_free_slots()


func has_item(item_resource: ItemResource) -> bool:
	return held_items.has(item_resource)


func get_top_item() -> ItemResource:
	if held_items.is_empty():
		return null
	return held_items.back()


func add_item_to_inventory(item_resource: ItemResource) -> bool:
	if not can_hold(item_resource):
		return false
	held_items.append(item_resource)
	_refresh_held_visuals()
	item_added.emit(item_resource)
	inventory_changed.emit()
	return true


func remove_item(item_resource: ItemResource) -> bool:
	var index := held_items.rfind(item_resource)
	if index == -1:
		return false
	held_items.remove_at(index)
	_refresh_held_visuals()
	item_removed.emit(item_resource)
	inventory_changed.emit()
	return true


func take_top_item() -> ItemResource:
	var item := get_top_item()
	if item != null:
		remove_item(item)
	return item


func drop_top_item(drop_position: Vector2) -> bool:
	var item := get_top_item()
	if item == null:
		return false

	var scene: PackedScene = item.world_scene if item.world_scene != null else default_item_scene
	if scene == null:
		push_warning("Inventory: no world scene to drop '%s'" % item.name)
		return false

	var parent := _get_drop_parent()
	if parent == null:
		return false

	var dropped := scene.instantiate()
	if "item_resource" in dropped:
		dropped.set("item_resource", item)
	parent.add_child(dropped)
	if dropped is Node2D:
		(dropped as Node2D).global_position = drop_position

	remove_item(item)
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
	for item in held_items:
		var sprite := Sprite2D.new()
		sprite.texture = item.texture
		sprite.scale = held_item_scale
		var item_height := 0.0
		if item.texture != null:
			item_height = item.texture.get_height() * absf(held_item_scale.y)
		sprite.position = Vector2(0.0, -stack_height - item_height / 2.0)
		stack_height += item_height + held_item_gap
		held_items_anchor.add_child(sprite)
		_held_sprites.append(sprite)
