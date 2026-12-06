extends Node2D
class_name ItemNode

@export var item_resource: Resource
@onready var sprite_2d: Sprite2D = $Sprite2D

func _ready() -> void:
	print(item_resource.texture)
	sprite_2d.texture = item_resource.texture
#
