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
