extends InteractableArea
class_name FishermanCorpse

@export var corpse_texture: Texture2D

@onready var sprite_2d: Sprite2D = $Sprite2D


func _ready() -> void:
	super._ready()

	if corpse_texture != null:
		sprite_2d.texture = corpse_texture

	enabled = false
	hide()
