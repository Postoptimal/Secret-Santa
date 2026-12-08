extends TileMapLayer
class_name NavigationPaintLayer

@export var visible_in_game: bool = false


func _ready() -> void:
	if not visible_in_game:
		self_modulate.a = 0.0
