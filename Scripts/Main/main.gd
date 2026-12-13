extends Node

#Useful tool for grouping export variables. Lowkey kinda pointless here. But I wanted to show it.
@export_group("Scenes")

# This should match a key in the SceneManager scenes dictionary.
# Example: "main", "paper_clip", "boss_room"
@export var current_level_scene: String = "main"


func _ready() -> void:
	GameData.last_death_cause = -1
	GameData.set_current_level(current_level_scene)
