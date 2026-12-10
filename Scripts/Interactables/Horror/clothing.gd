extends InteractableArea
class_name Clothing

@export var clothing_texture: Texture2D

@onready var sprite_2d: Sprite2D = $Sprite2D


func _ready() -> void:
	super._ready()

	if clothing_texture != null:
		sprite_2d.texture = clothing_texture

	enabled = false
	hide()
