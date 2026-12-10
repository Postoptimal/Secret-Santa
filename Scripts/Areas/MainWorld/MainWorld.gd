extends Node2D

@onready var statistic_list: StatisticList = $"../StatisticList"

@onready var terrain_tile_map_layer: TileMapLayer = $Exterior/SwitchableTerrainTileMapLayer
@onready var world_elements_tile_map_layer: TileMapLayer = $Exterior/SwitchableWorldElementsTileMapLayer

func _ready() -> void:
	conntect_signals()
	setup_world_nodes()
	
func conntect_signals() -> void:
	statistic_list.get_node("SnowAmount").connect("statistic_changed", update_terrain)

func setup_world_nodes() -> void:
	terrain_tile_map_layer.change_map_style(statistic_list.get_value_of("snowamount"))
	world_elements_tile_map_layer.change_map_style(statistic_list.get_value_of("snowamount"))
	
func update_terrain(old_terrain_index: int, new_terrain_index: int) -> void:
	terrain_tile_map_layer.change_map_style(new_terrain_index)
	world_elements_tile_map_layer.change_map_style(new_terrain_index)
