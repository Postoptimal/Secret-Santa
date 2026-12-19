extends Node2D
class_name ItemNode

@export var item_resource: ItemResource

@onready var sprite_2d: Sprite2D = $Sprite2D

var item_instance: ItemInstance

func _ready() -> void:
	if item_instance == null:
		if item_resource == null:
			push_warning("ItemNode: No item resource assigned.")
			return

		item_instance = ItemInstance.new(item_resource)
	else:
		item_resource = item_instance.definition
	add_to_group(&"world_items")
	sprite_2d.texture = item_resource.texture
	ReadableItemTint.apply_to(sprite_2d, item_resource)


## Spawn a configured world item at a story marker without marking it as moved.
static func spawn_at_marker(scene: PackedScene, resource: ItemResource, marker: Marker2D) -> ItemNode:
	var instance := scene.instantiate()
	var item := instance as ItemNode
	if item == null:
		instance.free()
		return null

	item.item_resource = resource
	marker.get_parent().add_child(item)
	item.global_position = marker.global_position
	return item
