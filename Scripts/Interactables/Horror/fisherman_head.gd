extends InteractableArea
class_name FishermanHead

@export var head_texture: Texture2D

@onready var sprite_2d: Sprite2D = $Sprite2D


func _ready() -> void:
	super._ready()

	if head_texture != null:
		sprite_2d.texture = head_texture

	enabled = false
	hide()


func reveal() -> void:
	show()
	enabled = true
