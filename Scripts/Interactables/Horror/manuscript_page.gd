extends InteractableArea
class_name ManuscriptPage

@export var page_texture: Texture2D

@onready var sprite_2d: Sprite2D = $Sprite2D


func _ready() -> void:
	super._ready()

	if page_texture != null:
		sprite_2d.texture = page_texture

	enabled = false
	hide()
