extends Resource
class_name ItemResource

@export var texture: Texture2D
@export var name: String
@export_range(1, 2, 1) var slots_taken: int = 1
@export var world_scene: PackedScene
