extends Node2D

@onready var statistic_list: StatisticList = $"../StatisticList"

@onready var terrain_tile_map_layer: TileMapLayer = $Exterior/SwitchableTerrainTileMapLayer
@onready var world_elements_tile_map_layer: TileMapLayer = $Exterior/SwitchableWorldElementsTileMapLayer
@onready var day_manager: DayManager = $"../Systems/DayManager"
@onready var paths_tile_map_layer: TileMapLayer = $Exterior/SwitchablePathsTileMapLayer
@onready var rocks_tile_map_layer: TileMapLayer = $Exterior/SwitchableRocksTileMapLayer

@onready var warmth_manager: WarmthManager = (
	$Characters/MainCharacterBody2D/WarmthManager
)

@onready var inside_destination: Marker2D = (
	$Doors/InsideDestination
)

#func setup_node_references

func _ready() -> void:
	connect_signals()
	setup_world_nodes()
	day_manager.day_started.connect(_on_day_started)
	
func connect_signals() -> void:
	statistic_list.get_node("SnowAmount").connect("statistic_changed", update_terrain)

func setup_world_nodes() -> void:
	var snow_amount: int = statistic_list.get_value_of("snowamount")

	terrain_tile_map_layer.change_map_style(snow_amount)
	world_elements_tile_map_layer.change_map_style(snow_amount)
	paths_tile_map_layer.change_map_style(snow_amount)
	rocks_tile_map_layer.change_map_style(snow_amount)
	
func update_terrain(_old_terrain_index: int, new_terrain_index: int) -> void:
	terrain_tile_map_layer.change_map_style(new_terrain_index)
	world_elements_tile_map_layer.change_map_style(new_terrain_index)
	paths_tile_map_layer.change_map_style(new_terrain_index)
	rocks_tile_map_layer.change_map_style(new_terrain_index)


func _on_day_started(_day: int) -> void:
	var config := day_manager.get_day_config()

	if config == null or not config.isolated:
		return

	if warmth_manager.current_location == WarmthManager.Location.COTTAGE:
		return

	var player := warmth_manager.get_parent() as CharacterBody2D

	if player == null:
		return

	player.velocity = Vector2.ZERO
	player.global_position = inside_destination.global_position

	warmth_manager.set_location(
		WarmthManager.Location.COTTAGE
	)

	print("Sophia has returned to the cottage.")
